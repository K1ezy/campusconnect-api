import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/api_constants.dart';
import '../errors/app_exception.dart';

class DioClient {
  DioClient._();
  static final DioClient _instance = DioClient._();
  factory DioClient() => _instance;

  static const _storage = FlutterSecureStorage();
  late final Dio _dio = _buildDio();

  Dio get dio => _dio;
  void Function()? onUnauthorized;

  Dio _buildDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'auth_token');
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          if (e.response?.statusCode == 401 &&
              !e.requestOptions.path.contains(ApiConstants.login)) {
            await _storage.delete(key: 'auth_token');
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
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return const NetworkException(
          'Connection timed out. Check your network.',
        );
      case DioExceptionType.connectionError:
        return const NetworkException('No internet connection.');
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
