import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:task_tracker/core/api/api_config.dart';
import 'package:task_tracker/core/api/api_exceptions.dart';
import 'package:task_tracker/core/auth/auth_storage.dart';

class UserApi {
  static const Duration _timeout = Duration(seconds: 10);

  static Future<Map<String, String>> _headers() async {
    final token = await AuthStorage.getToken();

    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<Map<String, dynamic>> getMe() async {
    try {
      final response = await http
          .get(
            Uri.parse('$apiBaseUrl/users/me'),
            headers: await _headers(),
          )
          .timeout(_timeout);

      if (response.statusCode == 401) {
        await AuthStorage.clear();
        throw UnauthorizedException();
      }

      if (response.statusCode != 200) {
        throw ApiException(_extractError(response));
      }

      return jsonDecode(response.body) as Map<String, dynamic>;
    } on SocketException {
      throw ApiException('Нет соединения с сервером');
    } on TimeoutException {
      throw ApiException('Сервер не отвечает');
    } on FormatException {
      throw ApiException('Некорректный ответ от сервера');
    }
  }

  static String _extractError(http.Response response) {
    try {
      final data = jsonDecode(response.body);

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

    return 'Не удалось получить пользователя';
  }
}