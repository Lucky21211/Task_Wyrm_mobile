import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:task_tracker/core/api/api_config.dart';

import 'api_exceptions.dart';
import '../auth/auth_storage.dart';
import '../../features/friends/models/friend_model.dart';

class FriendsApi {

  static Future<Map<String, String>> _authorizedHeaders() async {
    final token = await AuthStorage.getToken();

    if (token == null || token.isEmpty) {
      throw UnauthorizedException('Сессия истекла. Войдите снова.');
    }

    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static String _extractError(http.Response response) {
    try {
      final body = jsonDecode(response.body);

      if (body is Map<String, dynamic>) {
        final detail = body['detail'];
        if (detail != null && detail.toString().trim().isNotEmpty) {
          return detail.toString();
        }

        final message = body['message'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {}

    return 'Ошибка ${response.statusCode}';
  }

  static Future<List<FriendModel>> getFriends() async {
    try {
      final response = await http
          .get(
            Uri.parse('$apiBaseUrl/friends'),
            headers: await _authorizedHeaders(),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        throw UnauthorizedException('Сессия истекла. Войдите снова.');
      }

      if (response.statusCode != 200) {
        throw ApiException(_extractError(response));
      }

      final decoded = jsonDecode(response.body) as List<dynamic>;

      return decoded
          .map((e) => FriendModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on TimeoutException {
      throw ApiException('Сервер долго не отвечает');
    } on SocketException {
      throw ApiException('Нет соединения с сервером');
    }
  }

  static Future<List<FriendModel>> getLeaderboard() async {
    try {
      final response = await http
          .get(
            Uri.parse('$apiBaseUrl/friends/leaderboard'),
            headers: await _authorizedHeaders(),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        throw UnauthorizedException('Сессия истекла. Войдите снова.');
      }

      if (response.statusCode != 200) {
        throw ApiException(_extractError(response));
      }

      final decoded = jsonDecode(response.body) as List<dynamic>;

      return decoded
          .map((e) => FriendModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on TimeoutException {
      throw ApiException('Сервер долго не отвечает');
    } on SocketException {
      throw ApiException('Нет соединения с сервером');
    }
  }

  static Future<FriendModel> getFriend(String friendId) async {
    try {
      final response = await http
          .get(
            Uri.parse('$apiBaseUrl/friends/$friendId'),
            headers: await _authorizedHeaders(),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        throw UnauthorizedException('Сессия истекла. Войдите снова.');
      }

      if (response.statusCode != 200) {
        throw ApiException(_extractError(response));
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return FriendModel.fromJson(decoded);
    } on TimeoutException {
      throw ApiException('Сервер долго не отвечает');
    } on SocketException {
      throw ApiException('Нет соединения с сервером');
    }
  }

  static Future<FriendModel> addFriend({
    required String email,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$apiBaseUrl/friends'),
            headers: await _authorizedHeaders(),
            body: jsonEncode({
              'email': email.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        throw UnauthorizedException('Сессия истекла. Войдите снова.');
      }

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(_extractError(response));
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return FriendModel.fromJson(decoded);
    } on TimeoutException {
      throw ApiException('Сервер долго не отвечает');
    } on SocketException {
      throw ApiException('Нет соединения с сервером');
    }
  }
}