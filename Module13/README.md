# CampusConnect Module 13 Flutter Client

Aligned strictly to `campusconnect-module13-student_copy.pdf`. Connects to the Module 12 Laravel API using Dio 5 + `_AuthInterceptor` + `SharedPreferences`.

## Structure

- `lib/config.dart` — `AppConfig.baseUrl` (`--dart-define=BASE_URL=...`, default `http://10.0.2.2:8000/api/v1`)
- `lib/services/api_service.dart` — Singleton `ApiService()` with Bearer token injection and 401 redirect to `/login`
- `lib/models/` — `announcement.dart`, `event.dart`, `schedule.dart`, `notification.dart`
- `lib/screens/` — `home_screen.dart`, `announcements_screen.dart`, `events_screen.dart`, `schedule_screen.dart`, `notifications_screen.dart`, `login_screen.dart` (token-paste placeholder)
- `lib/widgets/` — `announcement_card.dart`, `event_card.dart`, `loading_error_widget.dart`

## Run & Verify

```powershell
flutter pub get
flutter analyze
flutter test
# Android emulator:
flutter run
# Web / custom host:
flutter run -d chrome --dart-define=BASE_URL=http://127.0.0.1:8000/api/v1
```
