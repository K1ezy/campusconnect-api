import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/api_constants.dart';
import '../errors/app_exception.dart';

class DioClient {
  DioClient._();
  static final DioClient _instance = DioClient._();
  factory DioClient() => _instance;

  static const _storage = FlutterSecureStorage();
  static const _baseUrlKey = 'custom_base_url_${ApiConstants.baseUrl}';
  String get tokenKey => 'auth_token_$currentBaseUrl';
  late final Dio _dio = _buildDio();

  Dio get dio => _dio;
  String get currentBaseUrl => _dio.options.baseUrl;
  void Function()? onUnauthorized;

  /// Loads any user-configured Server URL saved from the Login screen.
  Future<void> initBaseUrl() async {
    try {
      final saved = await _storage.read(key: _baseUrlKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _dio.options.baseUrl = normalizeBaseUrl(saved);
      }
    } catch (_) {
      // Keep default ApiConstants.baseUrl if secure storage is unavailable.
    }
  }

  /// Normalizes user-entered server URLs (adds http:// and /api if missing).
  static String normalizeBaseUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return ApiConstants.baseUrl;
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'http://$value';
    }
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    final uri = Uri.tryParse(value);
    if (uri != null && (uri.path.isEmpty || uri.path == '/')) {
      value = '$value/api';
    }
    return value;
  }

  Future<String> setBaseUrl(String raw) async {
    final normalized = normalizeBaseUrl(raw);
    _dio.options.baseUrl = normalized;
    await _storage.write(key: _baseUrlKey, value: normalized);
    return normalized;
  }

  Future<String> resetBaseUrl() async {
    await _storage.delete(key: _baseUrlKey);
    _dio.options.baseUrl = ApiConstants.baseUrl;
    return ApiConstants.baseUrl;
  }

  /// Returns true when [url] targets an ngrok tunnel host.
  static bool isNgrokUrl(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    return host.contains('ngrok');
  }

  /// Verifies reachability of the configured Laravel server (`/api/v1/health`).
  Future<void> checkHealth({String? overrideBaseUrl}) async {
    final target = overrideBaseUrl != null
        ? normalizeBaseUrl(overrideBaseUrl)
        : currentBaseUrl;
    final headers = <String, dynamic>{
      'Accept': 'application/json',
      if (isNgrokUrl(target)) 'ngrok-skip-browser-warning': 'true',
    };
    final probe = Dio(
      BaseOptions(
        baseUrl: target,
        connectTimeout: const Duration(seconds: 45),
        receiveTimeout: const Duration(seconds: 45),
        headers: headers,
      ),
    );
    try {
      await probe.get(ApiConstants.health);
    } on DioException catch (e) {
      throw mapError(e);
    }
  }

  Dio _buildDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 45),
        receiveTimeout: const Duration(seconds: 60),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (isNgrokUrl(options.baseUrl)) {
            options.headers['ngrok-skip-browser-warning'] = 'true';
          }
          final token = await _storage.read(key: tokenKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          final path = e.requestOptions.path;
          final isAuthEndpoint = path.contains(ApiConstants.login) ||
              path.contains(ApiConstants.register);
          if (e.response?.statusCode == 401 && !isAuthEndpoint) {
            await _storage.delete(key: tokenKey);
            onUnauthorized?.call();
          }
          return handler.next(e.copyWith(error: mapError(e)));
        },
      ),
    );

    // Never log Authorization headers containing the Bearer token.
    dio.interceptors.add(
      LogInterceptor(
        requestHeader: false,
        responseHeader: false,
        requestBody: true,
        responseBody: true,
      ),
    );

    return dio;
  }

  /// Extracts a typed AppException from a DioException.
  static AppException extractAppException(DioException e) {
    if (e.error is AppException) return e.error as AppException;
    return mapError(e);
  }

  /// Maps DioException -> typed AppException.
  static AppException mapError(DioException e) {
    final server = e.requestOptions.baseUrl.isNotEmpty
        ? e.requestOptions.baseUrl
        : ApiConstants.baseUrl;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return NetworkException(
          'Timed out connecting to $server. If using Render free tier, wait ~30s for the server to wake up and retry; otherwise check that your server is running.',
        );
      case DioExceptionType.connectionError:
        return NetworkException(
          'Cannot reach server ($server). Check the Server URL, internet/Wi-Fi connection, or wait ~30s if Render free tier is waking up.',
        );
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode ?? 0;
        final data = e.response?.data;
        final msg = (data is Map ? data['message'] as String? : null) ??
            'Server error';
        final rawErrors = data is Map ? data['errors'] : null;
        final errors = rawErrors is Map
            ? Map<String, dynamic>.from(rawErrors)
            : null;
        if (status >= 500) return ServerException(msg);
        return ClientException(msg, status, errors: errors);
      default:
        return UnknownException(e.message ?? 'An unexpected error occurred.');
    }
  }
}
