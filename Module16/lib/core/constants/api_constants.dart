class ApiConstants {
  ApiConstants._();

  // Permanent cloud Render API default; override with --dart-define=BASE_URL=...
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://campusconnect-api-4trz.onrender.com/api',
  );

  // Student endpoints (Module 15)
  static const String students = '/students';
  static String student(int id) => '/students/$id';

  // Announcements & Events endpoints (Module 12 / Module 16 RBAC)
  static const String announcements = '/v1/announcements';
  static String announcement(int id) => '/v1/announcements/$id';
  static const String events = '/v1/events';
  static String event(int id) => '/v1/events/$id';
  static String eventRsvp(int id) => '/v1/events/$id/rsvp';

  // Auth endpoints (Module 12/14 Sanctum API)
  static const String login = '/v1/auth/login';
  static const String register = '/v1/auth/register';
  static const String logout = '/v1/auth/logout';
  static const String me = '/v1/auth/me';
  static const String health = '/v1/health';

  // AI Assistant endpoints (Module 16 — server-proxied, no API keys in client)
  static const String chatbot = '/v1/chatbot';
  static const String chatbotHistory = '/v1/chatbot/history';
  static const String chatbotInfo = '/v1/chatbot/info';
  static String chatbotConversation(String id) => '/v1/chatbot/history/$id';

  // Pagination
  static const int defaultPerPage = 10;
}
