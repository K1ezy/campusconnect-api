# CampusConnect Module 16 — AI Campus Assistant + Student CRUD

Builds on Module 15 (Clean Architecture Students CRUD) by adding **Module 16 — Introduction to AI Integration**:

- **Server-Proxied AI Architecture (API Key Security):** Flutter calls Laravel (`/api/v1/chatbot`, `/api/v1/chatbot/history`, `/api/v1/chatbot/info`, `DELETE /api/v1/chatbot/history/{id}`). OpenAI / Gemini API keys live strictly in `Module12/.env` and are never embedded in the Flutter client.
- **Prompt Engineering:** `AiChatService` injects live read-only campus context (latest announcements, upcoming events, authenticated user role) and multi-turn conversation history, plus quick prompt templates in the Flutter UI.
- **Ethical Guardrails & Transparency:** Refuses academic dishonesty and private student data requests (`blocked: true`), displays an AI disclaimer banner, surfaces an **AI Security & Ethics** dialog, and tracks token usage (`tokens_used`).
- **Automatic Fallback:** Works out of the box with a deterministic campus rule-based responder when no API key is configured.

## Run with Local Gemma 4 (No API Key Required)

Run the launcher from the repository root. It uses
`D:\Libre-Library\models\Gemma4-Libre-Library` by default. Set `GEMMA4_HOME` or
pass `-ModelDirectory` if your model directory moves.

```powershell
.\Module12\start-gemma4.ps1
```

Wait for the readiness message, then start the Laravel API from `Module12`
with `php artisan serve --host=127.0.0.1 --port=8000`. Use these values in
`Module12/.env` for local inference.

```env
AI_PROVIDER=local
LOCAL_AI_URL=http://127.0.0.1:8091/v1/chat/completions
LOCAL_AI_MODEL=libre-gemma4-e4b
LOCAL_AI_TIMEOUT=25

# Or use Gemini / OpenAI:
# AI_PROVIDER=gemini
# GEMINI_API_KEY=your-gemini-key
# GEMINI_MODEL=gemini-2.5-flash
```

The launcher uses the draft model when available and retries with the main model
if draft startup fails. Logs are in `Module12/storage/logs/gemma4-draft.log` and
`Module12/storage/logs/gemma4.log`. When Gemma is unavailable, local mode uses
CampusConnect's database-backed answers.

## Codegen, Run & Verify

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test

# Android emulator on the same computer:
flutter run --dart-define=BASE_URL=http://10.0.2.2:8000/api
# Web on the same computer:
flutter run -d chrome --dart-define=BASE_URL=http://127.0.0.1:8000/api
```

A saved **Server URL** overrides the build setting. Set it to the matching local
Laravel URL on the sign-in screen. The Flutter client talks to Laravel, which
connects to Gemma over loopback.
