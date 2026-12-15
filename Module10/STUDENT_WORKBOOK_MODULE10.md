# Mobile Computing Course — Module 10 Student Workbook & Lab Guide
## Database Design, Migrations & Eloquent ORM
**Capstone Application:** CampusConnect  
**Platform / Stack:** Flutter (Frontend) • Laravel 11.x (Backend API) • MySQL 8.0+ / MariaDB 10.4+ • Eloquent ORM • Laravel Sanctum

---

## 1. Lesson Overview & Prerequisites

### 📝 Section 1 — Prerequisite & Overview Check (Completed Answers)

#### 1. In Module 9, why was CampusConnect API data considered unreliable?
- **Answer:** **B) Data was hardcoded in PHP arrays and not persisted to any database**
- **Explanation:** In Module 9, controllers returned in-memory PHP arrays. Any write operation (`POST`, `PUT`, `DELETE`) only simulated changes in memory during the single HTTP request lifecycle. When a new request arrived, the data reverted to its initial hardcoded state.

#### 2. Which best describes why poor database design impacts the Flutter UI?
- **Answer:** **B) Poor design → complex Eloquent queries → slow API → laggy Flutter UI**
- **Explanation:** Badly normalized tables or unindexed foreign keys lead to slow SQL queries (such as $N+1$ query issues). Slow API endpoints delay network responses to Flutter's `FutureBuilder` / state management, causing screen freezes, sluggish list scrolling, and dropped frames.

#### 3. What single Artisan command runs fresh migrations AND seeds the database in one step?
- **Answer:** 
  ```bash
  php artisan migrate:fresh --seed
  ```

#### 4. List at least FOUR effects that poor database design can have on a full-stack mobile application.
1. **High API Latency & UI Freezes:** Lack of indexes or unoptimized schema forces full table scans in MySQL, resulting in slow HTTP responses and visible stuttering or loading spinners in Flutter.
2. **N+1 Query Overhead & Server Congestion:** Inefficient Eloquent queries execute dozens to hundreds of queries per user request, exhausting server connection pools and memory.
3. **Data Inconsistency & Orphaned Records:** Omitting foreign key constraints and `cascadeOnDelete()` rules leads to dangling child records when parent users or events are deleted.
4. **Excessive Mobile Bandwidth & Battery Drain:** Denormalized responses send redundant data fields over cellular connections, rapidly draining mobile batteries and consuming user data plans.

---

## 2. Part A — Analyze Requirements (Section 8)

### A.1 — List of Entities Stored Permanently
1. `users` — Students, faculty, and system administrators who access CampusConnect.
2. `announcements` — Campus news, academic alerts, and system notices published by staff.
3. `events` — University activities, seminars, hackathons, and job fairs.
4. `event_rsvps` — Pivot records connecting students to the events they registered for.
5. `schedules` — Semester class timetable slots assigned to students.
6. `notifications` — Personalized notifications and alerts directed to individual accounts.
7. `chatbot_messages` — AI conversation history, queries, responses, and token usage for Module 16 context.

---

### A.2 — Key Attributes (Columns) per Entity

| Entity / Table | Key Attributes (Columns) |
|---|---|
| `users` | `id` (PK), `name`, `email` (unique), `password`, `student_id` (nullable), `role` (enum: student, admin, faculty), `profile_photo` (nullable), `created_at`, `updated_at` |
| `announcements` | `id` (PK), `user_id` (FK → users.id), `title`, `body`, `category` (indexed), `priority` (low, medium, high), `is_pinned` (indexed), `image_url` (nullable), `expires_at` (nullable), `created_at` (indexed), `updated_at` |
| `events` | `id` (PK), `user_id` (FK → users.id), `title`, `description`, `location`, `date` (indexed), `time_start`, `time_end`, `category` (indexed), `status` (upcoming, ongoing, past, cancelled), `capacity`, `is_free`, `contact_email`, `image_url`, `registration_deadline`, `timestamps` |
| `event_rsvps` | `id` (PK), `user_id` (FK → users.id), `event_id` (FK → events.id), `status` (confirmed, cancelled, attended), `rsvp_at`, `timestamps`, UNIQUE(`user_id`, `event_id`) |
| `schedules` | `id` (PK), `user_id` (FK → users.id), `subject_code`, `subject_name`, `instructor`, `room`, `day` (enum), `time_start`, `time_end`, `units`, `section`, `type`, `semester`, `school_year`, `timestamps`, indexes: `[user_id, day]`, `[user_id, school_year, semester]` |
| `notifications` | `id` (PK), `user_id` (FK → users.id), `title`, `message`, `type` (info, warning, success, alert), `icon`, `is_read`, `action_url`, `read_at`, `timestamps`, indexes: `[user_id, is_read]`, `created_at` |
| `chatbot_messages` | `id` (PK), `user_id` (FK → users.id), `message`, `response`, `conversation_id` (indexed), `tokens_used`, `timestamps`, index: `[user_id, created_at]` |

---

### A.3 — Entity Relationships

| From Table | Relationship Type | To Table | Via (Pivot) | Eloquent Method |
|---|---|---|---|---|
| `users` | One-to-Many | `announcements` | — | `$user->hasMany(Announcement::class)` |
| `users` | One-to-Many | `events` (organized) | — | `$user->hasMany(Event::class)` |
| `users` | Many-to-Many | `events` (RSVPs) | `event_rsvps` | `$user->belongsToMany(Event::class, 'event_rsvps')->withPivot('status', 'rsvp_at')` |
| `users` | One-to-Many | `schedules` | — | `$user->hasMany(Schedule::class)` |
| `users` | One-to-Many | `notifications` | — | `$user->hasMany(Notification::class)` |
| `users` | One-to-Many | `chatbot_messages`| — | `$user->hasMany(ChatbotMessage::class)` |
| `announcements`| Belongs-To | `users` | — | `$announcement->belongsTo(User::class)` |
| `events` | Belongs-To | `users` (organizer) | — | `$event->belongsTo(User::class, 'user_id')` |

---

### A.4 — Dependency Order: Migration Sequence
1. **`users` (Parent Table):** Must be created first because all foreign keys depend on `users.id`.
2. **`cache`, `jobs`, `personal_access_tokens`:** Framework support tables.
3. **`announcements`, `events`, `schedules`, `notifications`, `chatbot_messages`:** Child tables referencing `users.id`.
4. **`event_rsvps` (Junction / Pivot Table):** Must be created **after both `users` and `events`** because it references foreign keys from both tables (`user_id` and `event_id`).

---

## 3. Checkpoints Verification Summary

| Checkpoint | Requirement | Verification Command / Step | Status |
|---|---|---|---|
| **Checkpoint A** | Verify Entity List & Dependency Order | Review Section 2 schema and parent-to-child dependencies | ✅ Verified |
| **Checkpoint B** | Verify All Tables in Database | `php artisan migrate:status` & Database inspection | ✅ 10/10 Tables Created |
| **Checkpoint C** | Test Relationships in Laravel Tinker | `App\Models\User::first()->announcements` returns Collection | ✅ Verified |
| **Checkpoint D** | Verify Seeded Sample Data | `php artisan db:seed` runs without foreign key errors | ✅ 5 Seeders Completed |
| **Checkpoint E** | Run Eloquent Queries in App Context | `Announcement::with('user')->active()->get()->count() === 5` | ✅ 5 Active Records |
| **Checkpoint F** | Live Postman / Feature Tests Verification | `vendor/bin/phpunit` executes 26 tests | ✅ 26/26 Passed |

---

## 4. Section 9 — Flutter ↔ Laravel ↔ MySQL Integration Flow

```
Flutter Mobile App (Client)
   │
   │ 1. Student taps "Schedule" tab
   │ 2. ScheduleService.getSchedule() executes Dio GET request
   │    Header: Authorization: Bearer {sanctum_token}
   ▼
Laravel 11 API Gateway
   │ 3. routes/api.php matches Route::get('/schedules')
   │ 4. Middleware auth:sanctum validates bearer token
   │ 5. ScheduleController@index receives Request
   │ 6. Eloquent executes:
   │    Schedule::where('user_id', $user->id)->currentSemester()->get()
   ▼
MySQL 8.0 / MariaDB
   │ 7. Executes optimized query:
   │    SELECT * FROM schedules 
   │    WHERE user_id = 1 AND school_year = '2025-2026' AND semester = '1st'
   │    ORDER BY FIELD(day, ...), time_start ASC;
   ▼
Laravel JSON Response
   │ 8. Formats JSON: { success: true, data: { weekly_schedule: [...], summary: {...} } }
   ▼
Flutter Rendering
   │ 9. DaySchedule.fromJson() & ClassItem.fromJson() parse response
   │ 10. FutureBuilder renders day-by-day timetable cards on ScheduleScreen
```

---

## 5. Seeded Test Accounts

| Email | Password | Role | Student ID | Purpose |
|---|---|---|---|---|
| `admin@university.edu` | `admin@2025` | `admin` | — | Announcement publisher & Event manager |
| `msantos@university.edu` | `faculty@2025` | `faculty` | — | Instructor & Academic event organizer |
| `jreyes@university.edu` | `faculty@2025` | `faculty` | — | Instructor |
| `adizon@university.edu` | `faculty@2025` | `faculty` | — | Instructor |
| `cmendoza@university.edu` | `faculty@2025` | `faculty` | — | Instructor |
| `student@university.edu` | `password123` | `student` | `2021-00123` | Primary student test account (Schedules & Notifications) |
| `maria@university.edu` | `password123` | `student` | `2021-00456` | Student peer account |
| `pedro@university.edu` | `password123` | `student` | `2021-00789` | Student peer account |
| `ana@university.edu` | `password123` | `student` | `2021-01012` | Student peer account |
| `carlo@university.edu` | `password123` | `student` | `2022-00111` | Student peer account |
