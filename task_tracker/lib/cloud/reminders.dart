import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:timezone/timezone.dart' as tz;
import 'store.dart';

class Reminders {
  static const channel = MethodChannel('questify/reminders');
  static bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static Future<void> permission() async {
    if (android) await channel.invokeMethod('permission');
  }

  static Future<void> clear() async {
    if (android) await channel.invokeMethod('schedule', '[]');
  }

  final CloudStore store;
  final void Function(String) show;
  Timer? timer;
  String signature = '';
  final Set<String> seen = {};
  Reminders(this.store, this.show) {
    seen.addAll(List<String>.from(store.local('notified') ?? []));
    store.addListener(refresh);
    timer = Timer.periodic(const Duration(seconds: 25), (_) => refresh());
    refresh();
  }
  void dispose() {
    timer?.cancel();
    store.removeListener(refresh);
  }

  void refresh() {
    if (store.closed || !store.ready) return;
    final p = store.profile,
        loc = tz.getLocation(p['timezone'] ?? 'Europe/Moscow');
    final now = DateTime.now().millisecondsSinceEpoch, events = <Json>[];
    final quietFrom = p['quiet_from'] as int? ?? 22,
        quietUntil = p['quiet_until'] as int? ?? 8;
    for (final t in store.tasks) {
      if (isDone(t) || t['plan_on'] == null || t['reminder'] == null) continue;
      final day = DateTime.tryParse(t['plan_on']),
          time = t['reminder'].toString().split(':');
      if (day == null || time.length != 2) continue;
      var when = tz.TZDateTime(loc, day.year, day.month, day.day,
          int.parse(time[0]), int.parse(time[1]));
      final h = when.hour;
      final quiet = quietFrom < quietUntil
          ? (h >= quietFrom && h < quietUntil)
          : quietFrom > quietUntil && (h >= quietFrom || h < quietUntil);
      if (quiet)
        when = tz.TZDateTime(
            loc,
            day.year,
            day.month,
            day.day + (quietFrom > quietUntil && h >= quietFrom ? 1 : 0),
            quietUntil);
      final stamp = when.millisecondsSinceEpoch, key = '${t['id']}:$stamp';
      if (stamp > now) {
        events.add({'id': t['id'], 'at': stamp, 'title': t['title']});
      } else if (!android && now - stamp < 90000 && seen.add(key)) {
        show(t['title']);
        unawaited(store.setLocal(
            'notified', seen.toList().reversed.take(250).toList()));
      }
    }
    final wire = jsonEncode(events);
    if (android && signature != wire) {
      signature = wire;
      channel.invokeMethod('schedule', wire).catchError((Object _) {
        signature = '';
        return null;
      });
    }
  }
}
