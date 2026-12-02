import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:task_tracker/core/api/api_config.dart';
import 'package:task_tracker/core/api/api_exceptions.dart';
import 'package:task_tracker/core/auth/auth_storage.dart';

class AiTaskExpansion {
  final String title;
  final String description;
  final List<String> subtasks;

  /// 1 = easy, 2 = medium, 3 = hard
  final int difficulty;

  /// easy = 20, medium = 40, hard = 70
  final int xp;

  /// Короткая причина / пояснение от ИИ
  final String reason;

  AiTaskExpansion({
    required this.title,
    required this.description,
    required this.subtasks,
    required this.difficulty,
    required this.xp,
    required this.reason,
  });

  factory AiTaskExpansion.fromJson(Map<String, dynamic> json) {
    final payload = _extractPayload(json);

    final parsedDifficulty = _parseDifficulty(
      _pickFirst(payload, const [
        'difficulty',
        'recommended_difficulty',
        'difficulty_level',
        'level',
        'complexity',
      ]),
    );

    final parsedXp = _parseXp(
      _pickFirst(payload, const [
        'xp',
        'recommended_xp',
        'experience',
        'exp',
        'reward_xp',
      ]),
      parsedDifficulty,
    );

    return AiTaskExpansion(
      title: (_pickFirst(payload, const [
                'title',
                'improved_title',
                'task_title',
                'name',
              ]) ??
              '')
          .toString()
          .trim(),
      description: (_pickFirst(payload, const [
                    'description',
                    'improved_description',
                    'details',
                    'summary',
                    'task_description',
                  ]) ??
                  '')
              .toString()
              .trim(),
      subtasks: _parseSubtasks(
        _pickFirst(payload, const [
          'subtasks',
          'sub_tasks',
          'steps',
          'checklist',
          'items',
        ]),
      ),
      difficulty: parsedDifficulty,
      xp: parsedXp,
      reason: (_pickFirst(payload, const [
                'reason',
                'explanation',
                'comment',
                'why',
                'difficulty_reason',
              ]) ??
              '')
          .toString()
          .trim(),
    );
  }

  static Map<String, dynamic> _extractPayload(Map<String, dynamic> json) {
    final nestedKeys = ['data', 'result', 'task', 'response'];

    for (final key in nestedKeys) {
      final value = json[key];
      if (value is Map<String, dynamic>) {
        return value;
      }
    }

    return json;
  }

  static dynamic _pickFirst(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      if (json.containsKey(key) && json[key] != null) {
        return json[key];
      }
    }
    return null;
  }

  static List<String> _parseSubtasks(dynamic value) {
    if (value is List) {
      return value
          .map((e) {
            if (e is Map<String, dynamic>) {
              return (e['title'] ?? e['text'] ?? e['name'] ?? '').toString().trim();
            }
            return e.toString().trim();
          })
          .where((e) => e.isNotEmpty)
          .toList();
    }

    if (value is String) {
      return value
          .split('\n')
          .map((e) => e.replaceFirst(RegExp(r'^[-•\d\.\)\s]+'), '').trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return [];
  }

  static int _parseDifficulty(dynamic value) {
    if (value == null) return 2;

    if (value is int) {
      if (value <= 1) return 1;
      if (value == 2) return 2;
      return 3;
    }

    if (value is double) {
      final rounded = value.round();
      if (rounded <= 1) return 1;
      if (rounded == 2) return 2;
      return 3;
    }

    final raw = value.toString().trim().toLowerCase();

    if (raw.isEmpty) return 2;

    if (raw == '1' ||
        raw == 'easy' ||
        raw == 'low' ||
        raw == 'легко' ||
        raw == 'easy task' ||
        raw.contains('easy') ||
        raw.contains('легк') ||
        raw.contains('simple') ||
        raw.contains('low')) {
      return 1;
    }

    if (raw == '2' ||
        raw == 'medium' ||
        raw == 'normal' ||
        raw == 'middle' ||
        raw == 'средне' ||
        raw == 'medium task' ||
        raw.contains('medium') ||
        raw.contains('normal') ||
        raw.contains('middle') ||
        raw.contains('сред')) {
      return 2;
    }

    if (raw == '3' ||
        raw == 'hard' ||
        raw == 'high' ||
        raw == 'сложно' ||
        raw == 'hard task' ||
        raw.contains('hard') ||
        raw.contains('слож') ||
        raw.contains('difficult') ||
        raw.contains('high')) {
      return 3;
    }

    final asInt = int.tryParse(raw);
    if (asInt != null) {
      if (asInt <= 1) return 1;
      if (asInt == 2) return 2;
      return 3;
    }

    return 2;
  }

  static int _parseXp(dynamic value, int difficulty) {
    if (value is int && value > 0) {
      return value;
    }

    if (value is double && value > 0) {
      return value.round();
    }

    final raw = value?.toString().trim() ?? '';
    final parsed = int.tryParse(RegExp(r'\d+').stringMatch(raw) ?? '');
    if (parsed != null && parsed > 0) {
      return parsed;
    }

    return xpByDifficulty(difficulty);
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
}

class AiApi {

  static Future<AiTaskExpansion> expandTask({
    required String text,
  }) async {
    final token = await AuthStorage.getToken();

    if (token == null || token.isEmpty) {
      throw UnauthorizedException();
    }

    final normalizedText = text.trim();
    if (normalizedText.isEmpty) {
      throw ApiException('Введите текст задачи.');
    }

    try {
      final response = await http
          .post(
            Uri.parse('$apiBaseUrl/ai/expand-task'),
            headers: {
              HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
              HttpHeaders.acceptHeader: 'application/json',
              HttpHeaders.authorizationHeader: 'Bearer $token',
            },
            body: utf8.encode(jsonEncode({
              'text': normalizedText,
            })),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 401) {
        throw UnauthorizedException();
      }

      final responseText = _decodeResponseBody(response);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(_extractError(response, responseText));
      }

      if (responseText.isEmpty) {
        throw ApiException('ИИ вернул пустой ответ.');
      }

      final jsonText = _extractJsonText(responseText);
      final dynamic decoded = jsonDecode(jsonText);

      if (decoded is! Map<String, dynamic>) {
        throw ApiException('Некорректный ответ от ИИ.');
      }

      return AiTaskExpansion.fromJson(decoded);
    } on TimeoutException {
      throw ApiException('ИИ долго не отвечает. Попробуй ещё раз.');
    } on SocketException {
      throw ApiException('Нет соединения с сервером.');
    } on http.ClientException {
      throw ApiException('Ошибка сети при обращении к ИИ.');
    } on FormatException {
      throw ApiException('Сервер вернул некорректный JSON.');
    } catch (e) {
      if (e is ApiException || e is UnauthorizedException) rethrow;
      throw ApiException('Не удалось обработать задачу через ИИ.');
    }
  }

  static String _decodeResponseBody(http.Response response) {
    return utf8.decode(response.bodyBytes, allowMalformed: true).trim();
  }

  static String _extractJsonText(String responseText) {
    final trimmed = responseText.trim();

    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      return trimmed;
    }

    final fencedMatch = RegExp(r'```json\s*([\s\S]*?)\s*```', caseSensitive: false)
        .firstMatch(trimmed);
    if (fencedMatch != null) {
      return fencedMatch.group(1)!.trim();
    }

    final genericFencedMatch =
        RegExp(r'```\s*([\s\S]*?)\s*```').firstMatch(trimmed);
    if (genericFencedMatch != null) {
      return genericFencedMatch.group(1)!.trim();
    }

    final firstBrace = trimmed.indexOf('{');
    final lastBrace = trimmed.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace != -1 && lastBrace > firstBrace) {
      return trimmed.substring(firstBrace, lastBrace + 1).trim();
    }

    return trimmed;
  }

  static String _extractError(http.Response response, [String? responseText]) {
    try {
      final text = responseText ?? _decodeResponseBody(response);
      if (text.isEmpty) {
        return 'Ошибка ${response.statusCode}';
      }

      final jsonText = _extractJsonText(text);
      final data = jsonDecode(jsonText);

      if (data is Map<String, dynamic>) {
        final detail = data['detail'];

        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }

        if (detail is List) {
          final joined = detail
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .join('\n');

          if (joined.isNotEmpty) {
            return joined;
          }
        }

        final message = data['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }

        final error = data['error'];
        if (error is String && error.trim().isNotEmpty) {
          return error.trim();
        }
      }
    } catch (_) {}

    return 'Ошибка ${response.statusCode}';
  }
}