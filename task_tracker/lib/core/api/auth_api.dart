import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:task_tracker/core/api/api_config.dart';
import 'package:task_tracker/core/auth/auth_storage.dart';

class AuthApi {
  static const Duration _timeout = Duration(seconds: 10);

  static Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$apiBaseUrl/users/register'),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'name': name,
              'email': email,
              'password': password,
            }),
          )
          .timeout(_timeout);

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(_mapRegisterError(response));
      }
    } on SocketException {
      throw Exception('Нет соединения с сервером');
    } on TimeoutException {
      throw Exception('Сервер не отвечает');
    } on FormatException {
      throw Exception('Некорректный ответ от сервера');
    } catch (e) {
      rethrow;
    }
  }

  static Future<void> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$apiBaseUrl/users/login'),
            headers: {
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'email': email,
              'password': password,
            }),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        throw Exception(_mapLoginError(response));
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final token = data['access_token'] as String?;

      if (token == null || token.isEmpty) {
        throw Exception('Токен не пришёл с backend');
      }

      await AuthStorage.saveToken(token);
    } on SocketException {
      throw Exception('Нет соединения с сервером');
    } on TimeoutException {
      throw Exception('Сервер не отвечает');
    } on FormatException {
      throw Exception('Некорректный ответ от сервера');
    } catch (e) {
      rethrow;
    }
  }

  static Future<void> logout() async {
    await AuthStorage.clear();
  }

  static String _mapLoginError(http.Response response) {
    if (response.statusCode == 401) {
      return 'Неверный email или пароль';
    }

    if (response.statusCode >= 500) {
      return 'Ошибка сервера. Попробуй позже';
    }

    return _extractError(response);
  }

  static String _mapRegisterError(http.Response response) {
    final backendError = _extractError(response).toLowerCase();

    if (response.statusCode == 409 ||
        backendError.contains('already exists') ||
        backendError.contains('already registered') ||
        backendError.contains('already') ||
        backendError.contains('exists') ||
        backendError.contains('уже существует')) {
      return 'Пользователь с таким email уже существует';
    }

    if (response.statusCode >= 500) {
      return 'Ошибка сервера. Попробуй позже';
    }

    return _extractError(response);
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

    return 'Ошибка ${response.statusCode}';
  }
}