# CampusConnect API — Module 11
## Authentication API with Laravel Sanctum & Role-Based Access Control (RBAC)

### 📌 Overview
Module 11 completes the production-grade authentication and authorization layer for CampusConnect:
- **Token-based API Authentication:** Laravel Sanctum 4.x
- **Role-Based Access Control (RBAC):** Admin-only announcement creation/modification, faculty/admin event management, and student RSVP flow.
- **Session Management:** Single-session enforcement, single-device and multi-device logout, and token expiration configuration.
- **Security Protections:** Bcrypt password hashing, generic error messaging preventing user enumeration, and model attribute protection preventing password leakage.

---

### 🚀 Quick Start

1. **Verify Environment:**
   Ensure `.env` contains:
   ```env
   DB_CONNECTION=mysql
   DB_HOST=127.0.0.1
   DB_PORT=3307
   DB_DATABASE=campusconnect_db
   DB_USERNAME=root
   DB_PASSWORD=
   ```

2. **Run Migrations & Seeders (if needed):**
   ```bash
   php artisan migrate --force
   php artisan db:seed --force
   ```

3. **Start the API Server:**
   ```bash
   php artisan serve --port=8000
   ```

4. **Run the Test Suite:**
   ```bash
   php vendor/bin/phpunit
   ```
   The current suite has 43 passing tests, including token ability and role access checks.

---

### 🧪 Postman Test Suite
Import `CampusConnect_Module11.postman_collection.json` into Postman or Bruno.
The collection contains all 15 tests from Part F of the course guide with automated assertions and variable extraction:
- `01 - Register New User (Student)`
- `02 - Register Duplicate Email (Expect 422)`
- `03 - Login with Student Account`
- `04 - Login Wrong Password (Expect 401 Generic)`
- `05 - Get Profile (/me)`
- `06 - Update Profile Name`
- `07 - Admin Login`
- `08 - Student Creates Announcement (Expect 403 Forbidden)`
- `09 - Admin Creates Announcement (Expect 201 Created)`
- `10 - Faculty Login`
- `11 - Faculty Creates Event (Expect 201 Created)`
- `12 - Student Creates Event (Expect 403 Forbidden)`
- `13 - Logout (Student - Current Device)`
- `14 - Use Revoked Token on /me (Expect 401)`
- `15 - Logout All (Admin)`
