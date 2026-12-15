class ApiConstants {
  ApiConstants._();

  // Android emulator default; override with --dart-define=BASE_URL=http://<LAN-IP>:8000/api
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );

  // Student endpoints (Module 15)
  static const String students = '/students';
  static String student(int id) => '/students/$id';

  // Auth endpoints (Module 12/14 Sanctum API)
  static const String login = '/v1/auth/login';
  static const String logout = '/v1/auth/logout';
  static const String me = '/v1/auth/me';

  // Pagination
  static const int defaultPerPage = 10;
}
