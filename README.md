# CampusConnect — Full-Stack Laravel + Flutter + Local AI (Modules 9–16)

Coursework monorepo for **CS 416 — Mobile Computing 2 (NEMSU CITE)** containing the Laravel REST API progression (Modules 9–12, extended for Modules 15–16) and the Flutter mobile/web clients (Modules 13–16).

## Modules

| Folder | Description |
| --- | --- |
| `Module9/` | Laravel project setup and RESTful API foundations |
| `Module10/` | Eloquent models, migrations, seeders, and relationships |
| `Module11/` | Laravel Sanctum authentication, roles, and token abilities |
| `Module12/` | Full CampusConnect Laravel REST API (Announcements, Events + RSVP, Schedules, Notifications, **Module 15 Students CRUD**, and **Module 16 AI Campus Assistant** with local Gemma 4 / Gemini / OpenAI + Bruno & Postman collections) |
| `Module13/` | Flutter API client (Dio + AuthInterceptor + SharedPreferences) |
| `Module14/` | Flutter authentication flow (Splash, Login, Register, Profile) |
| `Module15/` | Flutter Students CRUD (Clean Architecture, Riverpod, GoRouter, Hive offline cache, Shimmer, Mockito unit tests) |
| `Module16/` | Flutter Students CRUD + **AI Campus Assistant** (server-proxied local Gemma 4 / Gemini / OpenAI, prompt templates, safety & ethics guardrails, unit tests) |

## Quick Start (Module 12 API + Module 16 Flutter + Local Gemma 4)

```powershell
# 1. Start local Gemma 4 (no API key required)
.\Module12\start-gemma4.ps1

# 2. Start XAMPP MySQL (port 3307), then migrate & serve Laravel
cd Module12
php artisan migrate --seed
php -S 127.0.0.1:8000 -t public public/index.php

# 3. Run Module 16 Flutter app
cd ..\Module16
flutter pub get
flutter run -d chrome --dart-define=BASE_URL=http://127.0.0.1:8000/api
```
