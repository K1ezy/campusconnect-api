# CampusConnect Module 16 — AI Campus Assistant + Student CRUD

Builds on Module 15 (Clean Architecture Students CRUD) by adding **Module 16 — Introduction to AI Integration**:

- **Server-Proxied AI Architecture (API Key Security):** Flutter calls Laravel (`/api/v1/chatbot`, `/api/v1/chatbot/history`, `/api/v1/chatbot/info`, `DELETE /api/v1/chatbot/history/{id}`). OpenAI / Gemini API keys live strictly in `Module12/.env` and are never embedded in the Flutter client.
- **Prompt Engineering:** `AiChatService` injects live read-only campus context (latest announcements, upcoming events, authenticated user role) and multi-turn conversation history, plus quick prompt templates in the Flutter UI.
- **Ethical Guardrails & Transparency:** Refuses academic dishonesty and private student data requests (`blocked: true`), displays an AI disclaimer banner, surfaces an **AI Security & Ethics** dialog, and tracks token usage (`tokens_used`).
- **Automatic Fallback:** Works out of the box with a deterministic campus rule-based responder when no API key is configured.

## Run with Local Gemma 4 (No API Key Required)

`Module12/.env` is preconfigured for your local Gemma 4 model in `D:\Libre-Library\models\Gemma4-Libre-Library`:

```powershell
# 1. Start local Gemma 4 server (http://127.0.0.1:8091)
.\Module12\start-gemma4.ps1
```

Or switch to cloud Gemini/OpenAI anytime in `Module12/.env`:

```env
AI_PROVIDER=local
LOCAL_AI_URL=http://127.0.0.1:8091/v1/chat/completions
LOCAL_AI_MODEL=gemma-4-E4B_q4_0-it

# Or use Gemini / OpenAI:
# AI_PROVIDER=gemini
# GEMINI_API_KEY=your-gemini-key
# GEMINI_MODEL=gemini-2.5-flash
```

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
