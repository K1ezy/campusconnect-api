# CampusConnect Module 15 — Full-Stack Student Management CRUD

Built to `campusconnect-module15-Flutter-CRUD.pdf` (Clean Architecture: Domain → Data → Presentation) with Riverpod, GoRouter, Dio + `FlutterSecureStorage`, Hive offline cache, Shimmer loading, and Mockito unit tests.

## Backend Prerequisite (`Module12/`)

1. Start XAMPP MySQL (port `3307`), then run in `Module12/`:
   ```powershell
   php artisan migrate --seed
   php artisan serve --host=0.0.0.0 --port=8000
   ```
2. Sign in using any seeded account (e.g., `student@university.edu` / `password123`).

## Codegen, Run & Verify

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test

# Android emulator (default http://10.0.2.2:8000/api):
flutter run
# Web / LAN device:
flutter run -d chrome --dart-define=BASE_URL=http://127.0.0.1:8000/api
```
