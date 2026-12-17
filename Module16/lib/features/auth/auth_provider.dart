import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthNotifier extends Notifier<AuthStatus> {
  static const _storage = FlutterSecureStorage();

  @override
  AuthStatus build() {
    DioClient().onUnauthorized = () {
      state = AuthStatus.unauthenticated;
    };
    Future.microtask(_restoreSession);
    return AuthStatus.unknown;
  }

  Future<void> _restoreSession() async {
    final token = await _storage.read(key: DioClient().tokenKey);
    if (token == null || token.isEmpty) {
      state = AuthStatus.unauthenticated;
      return;
    }
    try {
      await DioClient().dio.get(ApiConstants.me);
      state = AuthStatus.authenticated;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.delete(key: DioClient().tokenKey);
        state = AuthStatus.unauthenticated;
      } else {
        // Offline with a stored token: allow viewing Hive cache.
        state = AuthStatus.authenticated;
      }
    }
  }

  Future<void> login(String email, String password) async {
    try {
      final response = await DioClient().dio.post(
        ApiConstants.login,
        data: {'email': email, 'password': password},
      );
      final raw = Map<String, dynamic>.from(response.data as Map);
      final data = raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : raw;
      final token = data['token'] as String;
      await _storage.write(key: DioClient().tokenKey, value: token);
      state = AuthStatus.authenticated;
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? studentId,
  }) async {
    try {
      final payload = <String, dynamic>{
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
        if (studentId != null && studentId.trim().isNotEmpty)
          'student_id': studentId.trim(),
      };
      final response = await DioClient().dio.post(
        ApiConstants.register,
        data: payload,
      );
      final raw = Map<String, dynamic>.from(response.data as Map);
      final data = raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : raw;
      final token = data['token'] as String;
      await _storage.write(key: DioClient().tokenKey, value: token);
      state = AuthStatus.authenticated;
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<void> logout() async {
    try {
      await DioClient().dio.post(ApiConstants.logout);
    } catch (_) {}
    await _storage.delete(key: DioClient().tokenKey);
    state = AuthStatus.unauthenticated;
  }
}

final authStateProvider = NotifierProvider<AuthNotifier, AuthStatus>(
  AuthNotifier.new,
);
