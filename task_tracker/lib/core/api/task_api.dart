import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:task_tracker/core/api/api_config.dart';
import 'package:intl/intl.dart';
import 'package:task_tracker/core/api/api_exceptions.dart';
import 'package:task_tracker/core/auth/auth_storage.dart';
import 'package:task_tracker/features/tasks/models/task.dart';

class TaskApi {
  static const Duration _timeout = Duration(seconds: 10);

  static Future<Map<String, String>> _headers() async {
    final token = await AuthStorage.getToken();

    return {
      'Content-Type': 'application/json; charset=UTF-8',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<http.Response> _authorizedRequest(
    Future<http.Response> Function() request,
  ) async {
    try {
      final response = await request().timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthStorage.clear();
        throw UnauthorizedException();
      }

      return response;
    } on SocketException {
      throw ApiException('Нет соединения с сервером');
    } on TimeoutException {
      throw ApiException('Сервер не отвечает');
    } on FormatException {
      throw ApiException('Некорректный ответ от сервера');
    }
  }

  static String _priorityFromDifficulty(int difficulty) {
    switch (difficulty) {
      case 1:
        return 'low';
      case 3:
        return 'high';
      case 2:
      default:
        return 'medium';
    }
  }

  static int _difficultyFromPriority(String? priority) {
    switch ((priority ?? '').trim().toLowerCase()) {
      case 'low':
        return 1;
      case 'high':
        return 3;
      case 'medium':
      default:
        return 2;
    }
  }

  static int _normalizeDifficulty(dynamic value) {
    if (value is int) {
      if (value <= 1) return 1;
      if (value == 2) return 2;
      return 3;
    }

    final raw = value?.toString().trim().toLowerCase() ?? '';

    if (raw.isEmpty) return 2;

    if (raw == '1' ||
        raw == 'easy' ||
        raw == 'low' ||
        raw == 'легко' ||
        raw.contains('easy') ||
        raw.contains('low') ||
        raw.contains('легк')) {
      return 1;
    }

    if (raw == '2' ||
        raw == 'medium' ||
        raw == 'normal' ||
        raw == 'средне' ||
        raw.contains('medium') ||
        raw.contains('normal') ||
        raw.contains('сред')) {
      return 2;
    }

    if (raw == '3' ||
        raw == 'hard' ||
        raw == 'high' ||
        raw == 'сложно' ||
        raw.contains('hard') ||
        raw.contains('high') ||
        raw.contains('слож')) {
      return 3;
    }

    final parsed = int.tryParse(raw);
    if (parsed != null) {
      if (parsed <= 1) return 1;
      if (parsed == 2) return 2;
      return 3;
    }

    return 2;
  }

  static int xpByDifficulty(int difficulty) {
    switch (difficulty) {
      case 1:
        return 20;
      case 3:
        return 70;
      case 2:
      default:
        return 40;
    }
  }

  static String difficultyLabel(int difficulty) {
    switch (difficulty) {
      case 1:
        return 'Легко';
      case 3:
        return 'Сложно';
      case 2:
      default:
        return 'Средне';
    }
  }

  static DateTime? _parseApiDate(dynamic value) {
    if (value == null) return null;

    final raw = value.toString().trim();
    if (raw.isEmpty) return null;

    try {
      final dateOnlyRegExp = RegExp(r'^\d{4}-\d{2}-\d{2}$');
      if (dateOnlyRegExp.hasMatch(raw)) {
        final parts = raw.split('-');
        return DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }

      final parsed = DateTime.parse(raw);
      final local = parsed.isUtc ? parsed.toLocal() : parsed;

      return DateTime(local.year, local.month, local.day);
    } catch (_) {
      return null;
    }
  }

  static String? _serializeDueDate(DateTime? dueDate) {
    if (dueDate == null) return null;

    final normalized = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day,
    );

    return DateFormat('yyyy-MM-dd').format(normalized);
  }

  static Task _taskFromApi(Map<String, dynamic> json) {
    final status = (json['status'] as String? ?? 'todo').toLowerCase();

    final difficulty = json.containsKey('difficulty')
        ? _normalizeDifficulty(json['difficulty'])
        : _difficultyFromPriority(json['priority'] as String?);

    return Task(
      id: json['id']?.toString(),
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      difficulty: difficulty,
      deadline: _parseApiDate(json['due_date'] ?? json['deadline']),
      isCompleted: status == 'done',
      createdAt: _parseApiDate(json['created_at']),
    );
  }

  static Future<List<Task>> getTasks() async {
    final uri = Uri.parse('$apiBaseUrl/tasks');

    final response = await _authorizedRequest(
      () async => http.get(
        uri,
        headers: await _headers(),
      ),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractError(
        response,
        fallback: 'Не удалось получить задачи',
      ));
    }

    final responseText = utf8.decode(response.bodyBytes);
    final data = jsonDecode(responseText) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return items.map(_taskFromApi).toList();
  }

  static Future<Task> createTask({
    required String title,
    String? description,
    required int difficulty,
    DateTime? dueDate,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/tasks');

    final body = {
      'title': title,
      'description': description,
      'priority': _priorityFromDifficulty(difficulty),
      'status': 'todo',
      'due_date': _serializeDueDate(dueDate),
    };

    final response = await _authorizedRequest(
      () async => http.post(
        uri,
        headers: await _headers(),
        body: jsonEncode(body),
        encoding: utf8,
      ),
    );

    if (response.statusCode != 201) {
      throw ApiException(_extractError(
        response,
        fallback: 'Не удалось создать задачу',
      ));
    }

    final responseText = utf8.decode(response.bodyBytes);
    final data = jsonDecode(responseText) as Map<String, dynamic>;
    return _taskFromApi(data);
  }

  static Future<Task> updateTaskStatus({
    required String taskId,
    required bool isCompleted,
  }) async {
    final uri = Uri.parse('$apiBaseUrl/tasks/$taskId');

    final body = {
      'status': isCompleted ? 'done' : 'in_progress',
    };

    final response = await _authorizedRequest(
      () async => http.patch(
        uri,
        headers: await _headers(),
        body: jsonEncode(body),
        encoding: utf8,
      ),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractError(
        response,
        fallback: 'Не удалось обновить задачу',
      ));
    }

    final responseText = utf8.decode(response.bodyBytes);
    final data = jsonDecode(responseText) as Map<String, dynamic>;
    return _taskFromApi(data);
  }

  static Future<void> deleteTask(String taskId) async {
    final uri = Uri.parse('$apiBaseUrl/tasks/$taskId');

    final response = await _authorizedRequest(
      () async => http.delete(
        uri,
        headers: await _headers(),
      ),
    );

    if (response.statusCode != 204) {
      throw ApiException(_extractError(
        response,
        fallback: 'Не удалось удалить задачу',
      ));
    }
  }

  static Future<Map<String, dynamic>> getSummary() async {
    final uri = Uri.parse('$apiBaseUrl/tasks/summary');

    final response = await _authorizedRequest(
      () async => http.get(
        uri,
        headers: await _headers(),
      ),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractError(
        response,
        fallback: 'Не удалось получить summary',
      ));
    }

    final responseText = utf8.decode(response.bodyBytes);
    return jsonDecode(responseText) as Map<String, dynamic>;
  }

  static String _extractError(
    http.Response response, {
    required String fallback,
  }) {
    try {
      final responseText = utf8.decode(response.bodyBytes);
      final data = jsonDecode(responseText);

      if (data is Map<String, dynamic>) {
        final detail = data['detail'];

        if (detail is String && detail.isNotEmpty) {
          return detail;
        }

        if (detail is List && detail.isNotEmpty) {
          return detail.map((e) => e.toString()).join(', ');
        }

        final message = data['message'];
        if (message is String && message.isNotEmpty) {
          return message;
        }
      }
    } catch (_) {}

    if (response.statusCode >= 500) {
      return 'Ошибка сервера. Попробуй позже';
    }

    return fallback;
  }
}