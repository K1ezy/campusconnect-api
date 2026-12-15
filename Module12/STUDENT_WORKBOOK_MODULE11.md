# Mobile Computing Course — Module 11 Student Workbook & Lab Guide
## Authentication API with Laravel Sanctum & Role-Based Access Control (RBAC)
**Capstone Application:** CampusConnect  
**Platform / Stack:** Flutter (Frontend) • Laravel 11.x (Backend API) • MySQL 8.0+ • Laravel Sanctum 4.x (Token-Based)

---

## 1. Lesson Overview & Prerequisites

### 🔐 What Authentication & Authorization Mean in CampusConnect
- **Authentication (401 Unauthorized):** *"Who are you?"* Verifies user identity via credentials (email + password) and generates a cryptographic Bearer token.
- **Authorization (403 Forbidden):** *"What are you allowed to do?"* Enforces permissions based on user roles (`student`, `faculty`, `admin`).

```
FLUTTER APP                                    LARAVEL API / SANCTUM
─────────────────────────────────────────────────────────────────────────────
1. POST /api/v1/auth/register (or /login)  ──▶ Validates & returns Bearer token
2. Stores token securely (SecureStorage)       Tokens table stores SHA-256 hash
3. Sends: Authorization: Bearer {token}   ──▶ auth:sanctum checks token
4. Checks RBAC: EnsureIsAdmin / Faculty   ──▶ 403 Forbidden if unauthorized
5. POST /api/v1/auth/logout               ──▶ Revokes current token from DB
```

---

## 2. CampusConnect Role-Based Access Control (RBAC) Matrix

| Endpoint | Method | Role Allowed | Behavior if Unauthorized |
|:---|:---|:---|:---|
| `/api/v1/announcements` | `GET` | Student, Faculty, Admin | 401 if unauthenticated |
| `/api/v1/announcements/{id}` | `GET` | Student, Faculty, Admin | 401 if unauthenticated |
| `/api/v1/announcements` | `POST` | **Admin ONLY** | **403 Forbidden** (Blocked by `EnsureIsAdmin`) |
| `/api/v1/announcements/{id}` | `PUT` | **Admin ONLY** | **403 Forbidden** (Blocked by `EnsureIsAdmin`) |
| `/api/v1/announcements/{id}` | `DELETE` | **Admin ONLY** | **403 Forbidden** (Blocked by `EnsureIsAdmin`) |
| `/api/v1/events` | `GET` | Student, Faculty, Admin | 401 if unauthenticated |
| `/api/v1/events/{id}` | `GET` | Student, Faculty, Admin | 401 if unauthenticated |
| `/api/v1/events` | `POST` | **Faculty, Admin** | **403 Forbidden** for Students |
| `/api/v1/events/{id}` | `PUT` | **Faculty, Admin** | **403 Forbidden** for Students |
| `/api/v1/events/{id}` | `DELETE` | **Faculty, Admin** | **403 Forbidden** for Students |
| `/api/v1/events/{id}/rsvp` | `POST` | Student, Faculty | 409 if duplicate RSVP or full |
| `/api/v1/schedules` | `GET` | Student | 401 if unauthenticated |
| `/api/v1/notifications` | `GET` | All Authenticated Users | Returns own notifications |

---

## 3. Implementation Details

### Part A & B — Registration (`POST /api/v1/auth/register`)
- **Validation Rules:**
  - `name`: `required|string|max:255`
  - `email`: `required|string|email|max:255|unique:users,email`
  - `password`: `required|confirmed|Password::min(8)`
  - `student_id`: `nullable|string|max:20`
- **Security:**
  - Passwords hashed with `Hash::make()` (bcrypt).
  - New registrations automatically receive role `student`.
  - Passwords excluded from response via `formatUser()` and `User::$hidden`.

### Part C — Login (`POST /api/v1/auth/login`)
- **Credential Verification:**
  - Validates `email` and `password`.
  - Checks if `$user` exists before calling `Hash::check()` to avoid PHP fatal type errors.
  - Returns generic message `"Invalid credentials. Please check your email and password."` to prevent email enumeration.
- **Single-Session Enforcement:**
  - Calls `$user->tokens()->delete()` before generating a new token.

### Part D — Logout & Profile
- `POST /api/v1/auth/logout`: Single-device logout revoking only the active Bearer token (`$request->user()->currentAccessToken()->delete()`).
- `POST /api/v1/auth/logout-all`: Revokes all sessions (`$request->user()->tokens()->delete()`).
- `GET /api/v1/auth/me`: Returns user details (excluding password).
- `PUT /api/v1/auth/profile`: Updates user name and student ID with `$user->fresh()` reload.

### Part E — RBAC Middleware
1. **`App\Http\Middleware\EnsureIsAdmin`**:
   - Rejects non-admin users with HTTP 403:
     ```json
     {
       "success": false,
       "message": "Administrator access required. You do not have permission to perform this action."
     }
     ```
2. **`App\Http\Middleware\EnsureIsFaculty`**:
   - Rejects students with HTTP 403:
     ```json
     {
       "success": false,
       "message": "Faculty or administrator access required."
     }
     ```

---

## 4. Test Accounts

| Role | Email | Password | Allowed Write Actions |
|:---|:---|:---|:---|
| **Admin** | `admin@university.edu` | `admin@2025` | Announcements (Create/Update/Delete), Events (Create/Update/Delete) |
| **Faculty** | `msantos@university.edu` | `faculty@2025` | Events (Create/Update/Delete) |
| **Student** | `student@university.edu` | `password123` | RSVP to Events, View Schedule, Update Profile |

---

## 5. Verification Checklist (All 15 Tests)

1. [x] **01 - Register New User:** Returns 201 Created with user object & Bearer token.
2. [x] **02 - Duplicate Registration:** Returns 422 Unprocessable Entity with email error.
3. [x] **03 - Student Login:** Returns 200 OK with Bearer token.
4. [x] **04 - Invalid Credentials:** Returns 401 Unauthorized with generic message.
5. [x] **05 - Profile (/me):** Returns 200 OK with user profile without exposing password.
6. [x] **06 - Update Profile:** Returns 200 OK and changes persist in database.
7. [x] **07 - Admin Login:** Successfully logs in and receives admin token.
8. [x] **08 - Student Announcement Creation:** Returns **403 Forbidden** ("Administrator access required").
9. [x] **09 - Admin Announcement Creation:** Returns **201 Created** ("Announcement created successfully").
10. [x] **10 - Faculty Login:** Successfully logs in and receives faculty token.
11. [x] **11 - Faculty Event Creation:** Returns **201 Created** ("Event created successfully").
12. [x] **12 - Student Event Creation:** Returns **403 Forbidden** ("Faculty or administrator access required").
13. [x] **13 - Logout (Single Device):** Returns 200 OK and revokes active token.
14. [x] **14 - Revoked Token Check:** Calling `/auth/me` with old token returns **401 Unauthorized**.
15. [x] **15 - Logout All:** Returns 200 OK and revokes all tokens for user.
