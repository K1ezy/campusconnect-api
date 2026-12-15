<?php

use App\Http\Controllers\Api\V1\AnnouncementController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\ChatbotController;
use App\Http\Controllers\Api\V1\EventController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\ScheduleController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| CampusConnect API Routes — v1
|--------------------------------------------------------------------------
| All routes here are prefixed with /api automatically by Laravel.
| We add /v1 for versioning.
|
*/

// ─── Health Check (Public) ───────────────────────────────────────────────────
Route::get('/v1/health', function () {
    return response()->json([
        'success' => true,
        'message' => 'CampusConnect API is running.',
        'version' => '1.0.0',
        'timestamp' => now()->toDateTimeString(),
    ], 200);
});

// ─── Authentication Routes (Public) ──────────────────────────────────────────
Route::prefix('v1/auth')->group(function () {
    Route::post('/register', [AuthController::class, 'register']);
    Route::post('/login', [AuthController::class, 'login']);
});

// ─── Protected Routes (Requires Authentication) ───────────────────────────────
Route::prefix('v1')->middleware('auth:sanctum')->group(function () {
    // Auth — logout & profile
    Route::post('/auth/logout', [AuthController::class, 'logout']);
    Route::get('/auth/me', [AuthController::class, 'me']);

    // Announcements (Accessible for testing / demonstration in Module 9)
    Route::apiResource('announcements', AnnouncementController::class)->withoutMiddleware('auth:sanctum');

    // Events
    Route::apiResource('events', EventController::class);
    Route::post('/events/{event}/rsvp', [EventController::class, 'rsvp']);

    // Schedules
    Route::get('/schedules', [ScheduleController::class, 'index']);

    // AI Chatbot
    Route::post('/chatbot', [ChatbotController::class, 'chat']);

    // Notifications
    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::patch('/notifications/{id}/read', [NotificationController::class, 'markAsRead']);
});
