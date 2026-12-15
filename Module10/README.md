# CampusConnect API — Module 10: Database Design, Migrations & Eloquent ORM

This repository represents the completed **Module 10** of the **Mobile Computing Course** for the **CampusConnect** capstone application.

In this module, the CampusConnect backend transitions from hardcoded PHP arrays (Module 9) to a fully database-driven REST API powered by MySQL/MariaDB, Laravel 11 Migrations, and Eloquent ORM.

---

## 🚀 Key Achievements in Module 10

1. **Normalized Database Schema**:
   - 7 Core application tables: `users`, `announcements`, `events`, `event_rsvps`, `schedules`, `notifications`, `chatbot_messages`.
   - Foreign key constraints with `cascadeOnDelete()` to maintain referential integrity.
   - Composite unique constraints (`user_id`, `event_id`) on pivot tables preventing duplicate registrations.
   - Tailored indexes on frequently filtered columns (`category`, `is_pinned`, `[user_id, is_read]`, `created_at`).

2. **Eloquent ORM Models**:
   - Explicit `$fillable` mass-assignment guards and `$casts` for dates, booleans, and integers.
   - Relationships configured across all models: `hasMany`, `belongsTo`, `belongsToMany` with pivot timestamps and metadata.
   - Query Scopes: `scopeActive`, `scopePinned`, `scopeByCategory`, `scopeUpcoming`, `scopeCurrentSemester`, `scopeForDay`, `scopeUnread`, `scopeByType`.
   - Accessors: `seats_available` and `is_full` on the `Event` model.

3. **Safe, Re-runnable Seeders**:
   - Uses `firstOrCreate()` to guarantee idempotent database seeding without primary key or unique index conflicts.
   - Complete seed sets: 1 admin, 4 faculty, 5 students, 5 announcements, 3 events with RSVPs, 7 weekly class schedule slots, and 5 student notifications.

4. **Eloquent Controllers with Security & Performance**:
   - Eager loading (`with('user:id,name,role')`) preventing N+1 query performance degradation.
   - IDOR prevention: All student notifications and timetable queries strictly filter by `$request->user()->id`.
   - Business rule enforcement: Event RSVP checks capacity limits (`is_full`) and duplicate attempts before persisting records.

5. **Sanctum Authentication**:
   - Real token generation and authorization using `auth:sanctum`.

---

## 🛠 Project Structure

```
Module10/
├── app/
│   ├── Http/
│   │   ├── Controllers/Api/V1/
│   │   │   ├── AnnouncementController.php   # Full Eloquent CRUD with eager loading & scopes
│   │   │   ├── AuthController.php           # Real Sanctum auth (login, register, me, logout)
│   │   │   ├── ChatbotController.php        # AI query logging (Module 16 preview)
│   │   │   ├── EventController.php          # Events list, show, and capacity-guarded RSVP
│   │   │   ├── NotificationController.php   # Notifications list, markAsRead, and delete
│   │   │   └── ScheduleController.php       # Weekly timetable grouped by day + unit totals
│   │   └── Traits/
│   │       └── ApiResponseTrait.php         # Standardized JSON response envelope
│   └── Models/
│       ├── Announcement.php
│       ├── ChatbotMessage.php
│       ├── Event.php
│       ├── EventRsvp.php
│       ├── Notification.php
│       ├── Schedule.php
│       └── User.php
├── database/
│   ├── migrations/                          # 10 ordered migration files
│   └── seeders/                             # 5 idempotent seeders + DatabaseSeeder
├── routes/
│   └── api.php                              # Versioned API routes under /api/v1/
├── tests/
│   └── Feature/                             # 26 automated PHPUnit tests (140 assertions)
├── CampusConnect_Module10.postman_collection.json # 12 Part F verification requests
└── STUDENT_WORKBOOK_MODULE10.md             # Complete workbook assessment answers
```

---

## 📋 Running the Application

### 1. Database Configuration
Ensure MySQL or MariaDB is running, and configure `.env`:
```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3307          # Or 3306 according to local service port
DB_DATABASE=campusconnect_db
DB_USERNAME=root
DB_PASSWORD=
```

### 2. Run Fresh Migrations and Seeders
```bash
php artisan migrate:fresh --seed
```

### 3. Start Development Server
```bash
php artisan serve
```
Server runs at `http://127.0.0.1:8000`.

---

## 🧪 Testing

### Running the Automated Test Suite
To run all 26 feature tests:
```bash
vendor/bin/phpunit
```
Expected output:
```text
OK (26 tests, 140 assertions)
```

### Testing with Postman
1. Import `CampusConnect_Module10.postman_collection.json` into Postman.
2. Execute **"01. Authentication -> Step 1: Login"** with `student@university.edu` / `password123`.
   - The test script automatically captures the Sanctum bearer token and sets it in the collection variable `{{token}}`.
3. Execute the 12 Part F requests sequentially to verify database reads, writes, updates, and deletes.
