# CampusConnect Module 14 Flutter Authentication

Aligned strictly to `campusconnect-module14-student_copy.pdf`. Builds the complete authentication flow on top of the Module 13 API client.

## Deliverables

- `lib/services/auth_service.dart` — Singleton `AuthService()` (`login`, `register`, `getMe`, `logout`, `updateProfile`, `getCachedUser`, `clearAuthData`)
- `lib/screens/splash_screen.dart` — Startup session restore (`auth_token` + `GET /auth/me`)
- `lib/screens/login_screen.dart` — Validated login with 401 banner, 422 field errors, and stack clearing
- `lib/screens/register_screen.dart` — Full registration form with password confirmation and 422 field errors
- `lib/screens/profile_screen.dart` — Cache-first profile view/edit + logout confirmation dialog
- `lib/screens/home_screen.dart` — 5-tab navigation (News, Events, Schedule, Alerts with live badge, Profile)
- `lib/main.dart` — Starts on `/splash` with all named routes registered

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
