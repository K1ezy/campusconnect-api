import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../main.dart' show navigatorKey;

class _AuthInterceptor extends Interceptor {
  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Do not redirect on /auth/login 401 so LoginScreen can display the error banner.
    if (err.response?.statusCode == 401 &&
        !err.requestOptions.path.startsWith('/auth/login')) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('user_data');
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (route) => false,
      );
    }
    handler.next(err);
  }
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    _init();
  }

  late final Dio _dio;
  Dio get dio => _dio;

  void _init() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
    _dio.interceptors.add(_AuthInterceptor());
  }

  // ── LOGIN ────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _dio.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    final data = Map<String, dynamic>.from(response.data['data'] as Map);
    await _saveAuthData(data);
    return Map<String, dynamic>.from(data['user'] as Map);
  }

  // ── REGISTER ─────────────────────────────────────────────────────
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    String? studentId,
  }) async {
    final response = await _dio.post(
      '/auth/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': password,
        if (studentId != null && studentId.isNotEmpty) 'student_id': studentId,
      },
    );
    final data = Map<String, dynamic>.from(response.data['data'] as Map);
    await _saveAuthData(data);
    return Map<String, dynamic>.from(data['user'] as Map);
  }

  // ── GET CURRENT USER ─────────────────────────────────────────────
  Future<Map<String, dynamic>> getMe() async {
    final response = await _dio.get('/auth/me');
    final user = Map<String, dynamic>.from(response.data['data'] as Map);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user));
    return user;
  }

  // ── LOGOUT ───────────────────────────────────────────────────────
  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {}
    await clearAuthData();
  }

  // ── UPDATE PROFILE ───────────────────────────────────────────────
  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? studentId,
  }) async {
    final response = await _dio.put(
      '/auth/profile',
      data: {
        if (name != null) 'name': name,
        if (studentId != null) 'student_id': studentId,
      },
    );
    final user = Map<String, dynamic>.from(response.data['data'] as Map);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user));
    return user;
  }

  // ── CACHED USER ──────────────────────────────────────────────────
  Future<Map<String, dynamic>?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('user_data');
    return json != null
        ? Map<String, dynamic>.from(jsonDecode(json) as Map)
        : null;
  }

  // ── HELPERS ──────────────────────────────────────────────────────
  Future<void> _saveAuthData(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', data['token'] as String);
    await prefs.setString('user_data', jsonEncode(data['user']));
  }

  Future<void> clearAuthData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_data');
  }
}
