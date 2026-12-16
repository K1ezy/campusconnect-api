import 'package:campus_connect/core/errors/app_exception.dart';
import 'package:campus_connect/core/network/dio_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizeBaseUrl adds http scheme and /api path when omitted', () {
    expect(
      DioClient.normalizeBaseUrl('192.168.1.47:8000'),
      'http://192.168.1.47:8000/api',
    );
    expect(
      DioClient.normalizeBaseUrl('http://192.168.1.47:8000/'),
      'http://192.168.1.47:8000/api',
    );
    expect(
      DioClient.normalizeBaseUrl('https://campus.example.com/api/'),
      'https://campus.example.com/api',
    );
  });

  test('mapError includes actual unreachable server URL on connectionError',
      () {
    final err = DioException(
      requestOptions: RequestOptions(
        baseUrl: 'http://192.168.1.36:8000/api',
        path: '/v1/auth/login',
      ),
      type: DioExceptionType.connectionError,
    );

    final mapped = DioClient.mapError(err);
    expect(mapped, isA<NetworkException>());
    expect(mapped.message, contains('http://192.168.1.36:8000/api'));
    expect(mapped.message, isNot(equals('No internet connection.')));
  });
}
