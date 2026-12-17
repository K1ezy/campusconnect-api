import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import 'auth_user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

final currentUserProvider = StateProvider<AuthUser?>((ref) => null);

class AuthNotifier extends Notifier<AuthStatus> {
  static const _storage = FlutterSecureStorage();

  @override
  AuthStatus build() {
    DioClient().onUnauthorized = () {
      ref.read(currentUserProvider.notifier).state = null;
      state = AuthStatus.unauthenticated;
    };
    Future.microtask(_restoreSession);
    return AuthStatus.unknown;
  }

  Future<void> _restoreSession() async {
    final token = await _storage.read(key: DioClient().tokenKey);
    if (token == null || token.isEmpty) {
      ref.read(currentUserProvider.notifier).state = null;
      state = AuthStatus.unauthenticated;
      return;
    }
    try {
      final response = await DioClient().dio.get(ApiConstants.me);
      final user = _extractUser(response.data);
      if (user != null) {
        ref.read(currentUserProvider.notifier).state = user;
      }
      state = AuthStatus.authenticated;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.delete(key: DioClient().tokenKey);
        ref.read(currentUserProvider.notifier).state = null;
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
      final user = _extractUser(data);
      if (user != null) {
        ref.read(currentUserProvider.notifier).state = user;
      }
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
      final user = _extractUser(data);
      if (user != null) {
        ref.read(currentUserProvider.notifier).state = user;
      }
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
    ref.read(currentUserProvider.notifier).state = null;
    state = AuthStatus.unauthenticated;
  }

  AuthUser? _extractUser(dynamic rawPayload) {
    if (rawPayload is! Map) return null;
    final map = Map<String, dynamic>.from(rawPayload);
    if (map['user'] is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(map['user'] as Map));
    }
    if (map['data'] is Map) {
      final inner = Map<String, dynamic>.from(map['data'] as Map);
      if (inner['user'] is Map) {
        return AuthUser.fromJson(
          Map<String, dynamic>.from(inner['user'] as Map),
        );
      }
      if (inner['email'] != null) {
        return AuthUser.fromJson(inner);
      }
    }
    if (map['email'] != null) {
      return AuthUser.fromJson(map);
    }
    return null;
  }
}

final authStateProvider = NotifierProvider<AuthNotifier, AuthStatus>(
  AuthNotifier.new,
);
