import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/api/api_config.dart';
import '../core/auth/auth_storage.dart';

typedef Json = Map<String, dynamic>;

String newId() => const Uuid().v4();
List<Json> records(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);
bool isDone(Json t) => t['status'] == 'done';
int reward(Json task) =>
    task['reward_xp'] as int? ??
    {'low': 20, 'medium': 40, 'high': 70}[task['priority']] ??
    20;
String assessmentLabel(Json task) => switch (task['assessment']) {
      'pending' => 'Дракон оценивает задачу',
      'retry' => 'Оценим, когда помощник будет на связи',
      'ready' => '${const {
          1: "Легко",
          2: "Средне",
          3: "Сложно"
        }[task['difficulty']]} · ${reward(task)} XP',
      _ => '${reward(task)} XP'
    };

int stageFor(int level) => level >= 25
    ? 3
    : level >= 12
        ? 2
        : level >= 5
            ? 1
            : 0;
Json? findRecord(Iterable<Json> rows, dynamic id) {
  for (final row in rows) {
    if (row['id'] == id) return row;
  }
  return null;
}

class ApiFailure implements Exception {
  final int status;
  final String message;
  ApiFailure(this.status, this.message);
  @override
  String toString() => message;
}

class CloudStore extends ChangeNotifier {
  final String token;
  final String userId;
  final Box box;
  Json base = {};
  List<Json> pending = [];
  bool syncing = false, offline = false, closed = false, expired = false;
  String? problem;
  Timer? _poll, _assessmentPoll;
  int rewardEvent = 0, lastReward = 0;
  Json data = {};
  CloudStore._(this.token, this.userId, this.box);

  static Future<CloudStore> open() async {
    final token = await AuthStorage.getToken();
    if (token == null) throw ApiFailure(401, 'Войдите в аккаунт');
    final payload = jsonDecode(utf8
        .decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))));
    final id = payload['sub'] as String;
    final store = CloudStore._(token, id, await Hive.openBox('cloud_$id'));
    final cache = store.box.get('workspace');
    if (cache is String) {
      final saved = jsonDecode(cache);
      store.base = Map<String, dynamic>.from(saved['base']);
      store.pending = records(saved['pending']);
    }
    store._rebuild();
    await store.sync();
    store._poll =
        Timer.periodic(const Duration(seconds: 30), (_) => store.sync());
    return store;
  }

  Json get profile => Map<String, dynamic>.from(data['profile'] ?? {});
  List<Json> get tasks => records(data['tasks']);
  List<Json> get quests => records(data['quests']);
  bool get ready => base.containsKey('user_id');
  DateTime get now => inProfileZone(DateTime.now());
  DateTime inProfileZone(DateTime time) {
    try {
      return tz.TZDateTime.from(
          time, tz.getLocation(profile['timezone'] ?? 'Europe/Moscow'));
    } catch (_) {
      return time.toLocal();
    }
  }

  String get today => dayKey(now);
  int get xp => tasks.where(isDone).fold(0, (n, t) => n + reward(t));
  int get level => 1 + xp ~/ 100;
  int get stage => stageFor(level);
  List<Json> steps(String questId) => tasks
      .where((t) => t['quest_id'] == questId)
      .toList()
    ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
  String label(String key, String fallback) =>
      (profile[key] as String?) ?? fallback;

  Future<dynamic> request(String path,
      {String method = 'GET',
      Json? body,
      Duration timeout = const Duration(seconds: 12)}) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    final req = http.Request(method, uri)
      ..headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json'
      });
    if (body != null) req.body = jsonEncode(body);
    final reply =
        await http.Response.fromStream(await req.send().timeout(timeout))
            .timeout(timeout);
    final raw = utf8.decode(reply.bodyBytes);
    if (reply.statusCode >= 400) {
      dynamic detail;
      try {
        detail = jsonDecode(raw)['detail'];
      } catch (_) {}
      throw ApiFailure(
          reply.statusCode,
          detail is String
              ? detail
              : 'Не удалось сохранить изменения (${reply.statusCode})');
    }
    return raw.isEmpty ? null : jsonDecode(raw);
  }

  void _notify() {
    if (!closed) notifyListeners();
  }

  Future<void> _persist() =>
      box.put('workspace', jsonEncode({'base': base, 'pending': pending}));
  void _rebuild() {
    data = jsonDecode(jsonEncode(base)) as Json;
    final tasks = records(data['tasks']), quests = records(data['quests']);
    final profile = Map<String, dynamic>.from(data['profile'] ?? {});
    for (final change in pending) {
      for (final q in records(change['quests'])) {
        final old = findRecord(quests, q['id']);
        if (old == null) {
          quests.add({...q, 'created_at': change['_at']});
        } else {
          old.addAll(q);
        }
      }
      for (final edit in records(change['tasks'])) {
        var row = findRecord(tasks, edit['id']);
        if (row == null && edit['create'] == true) {
          row = {
            'id': edit['id'],
            'status': 'todo',
            'priority': 'low',
            'position': 0,
            'minutes': 15,
            'focus_note': '',
            'created_at': change['_at']
          };
          tasks.add(row);
        }
        if (row == null) continue;
        if (edit.containsKey('status') && edit['status'] != row['status']) {
          row['completed_at'] = edit['status'] == 'done' ? change['_at'] : null;
        }
        if (edit['create'] == true ||
            (!isDone(row) &&
                ['title', 'description']
                    .any((k) => edit.containsKey(k) && row![k] != edit[k]))) {
          row.addAll({
            'assessment': 'pending',
            'reward_xp': 0,
            'reason': '',
            'difficulty': null
          });
        }
        final checklist = records(row['checklist']);
        for (final item in records(edit['checklist'])) {
          final existing = findRecord(checklist, item['id']);
          if (existing == null) {
            checklist.add(item);
          } else {
            existing.addAll(item);
          }
        }
        row.addAll(edit);
        row['checklist'] = checklist;
      }
      tasks.removeWhere(
          (t) => (change['remove_tasks'] as List? ?? []).contains(t['id']));
      profile.addAll(Map<String, dynamic>.from(change['profile'] ?? {}));
    }
    data.addAll({'tasks': tasks, 'quests': quests, 'profile': profile});
    _notify();
  }

  Future<void> change(Json update) async {
    final entry = {
      ...update,
      'id': newId(),
      '_at': DateTime.now().toUtc().toIso8601String()
    };
    pending.add(entry);
    try {
      await _persist();
    } catch (_) {
      pending.remove(entry);
      rethrow;
    }
    _rebuild();
    unawaited(sync());
  }

  Future<void> editTask(Json patch) => change({
        'tasks': [patch]
      });
  Future<void> editProfile(Json patch) => change({'profile': patch});
  Future<void> toggle(Json task) async {
    final done = !isDone(task);
    if (done) {
      lastReward = reward(task);
      rewardEvent++;
    }
    await editTask({'id': task['id'], 'status': done ? 'done' : 'todo'});
  }

  Future<void> sync() async {
    if (syncing || closed || expired) return;
    syncing = true;
    _notify();
    try {
      do {
        while (pending.isNotEmpty && !closed) {
          final first = pending.first;
          final wire = Map<String, dynamic>.from(first)..remove('_at');
          try {
            await request('/workspace/changes', method: 'POST', body: wire);
          } on ApiFailure catch (e) {
            if ([400, 403, 404, 409, 422].contains(e.status)) {
              problem = e.message;
              pending.removeWhere((p) => p['id'] == first['id']);
              await _persist();
              _rebuild();
              continue;
            }
            rethrow;
          }
          // Keep the acknowledged edit visible until a fresh server snapshot is available.
          final previous = pending;
          pending = [first];
          _rebuild();
          base = data;
          pending = previous..removeWhere((p) => p['id'] == first['id']);
          await _persist();
          _rebuild();
        }
        if (closed) return;
        final unsettled = {
          for (final t in tasks)
            if (isDone(t) && reward(t) == 0) t['id']
        };
        base = Map<String, dynamic>.from(await request('/workspace'));
        final credited = records(base['tasks'])
            .where((t) => unsettled.contains(t['id']) && isDone(t))
            .fold<int>(0, (sum, t) => sum + reward(t));
        if (credited > 0) {
          lastReward = credited;
          rewardEvent++;
        }
        await _persist();
        _rebuild();
      } while (pending.isNotEmpty && !closed);
      final shelf = records(local('quest_trophies'));
      var changed = false;
      for (final q in quests) {
        final list = steps(q['id']);
        if (list.isEmpty ||
            !list.every(isDone) ||
            findRecord(shelf, q['id']) != null) continue;
        final dates = list
            .map((t) => t['completed_at']?.toString() ?? today)
            .toList()
          ..sort();
        shelf.add({'id': q['id'], 'title': q['title'], 'date': dates.last});
        changed = true;
      }
      if (changed) await setLocal('quest_trophies', shelf);
      offline = false;
      _assessmentPoll?.cancel();
      if (tasks.any((t) => t['assessment'] == 'pending')) {
        _assessmentPoll = Timer(const Duration(seconds: 5), sync);
      }
    } on ApiFailure catch (e) {
      expired = e.status == 401;
      problem = e.message;
      offline = !expired;
    } catch (_) {
      offline = true;
    } finally {
      syncing = false;
      _notify();
    }
  }

  Future<void> setLocal(String key, dynamic value) async {
    await box.put(key, jsonEncode(value));
    _notify();
  }

  dynamic local(String key) {
    final v = box.get(key);
    return v is String ? jsonDecode(v) : null;
  }

  @override
  void dispose() {
    closed = true;
    _assessmentPoll?.cancel();
    _poll?.cancel();
    super.dispose();
  }
}
