<?php

use App\Http\Controllers\Api\StudentController;
use App\Http\Controllers\Api\V1\AnnouncementController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\ChatbotController;
use App\Http\Controllers\Api\V1\EventController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\ScheduleController;
use App\Http\Middleware\EnsureIsAdmin;
use App\Http\Middleware\EnsureIsFaculty;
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

// ─── Public routes (no token needed) ─────────────────────────────────────────
Route::prefix('v1/auth')->group(function () {
    Route::post('/register', [AuthController::class, 'register']);
    Route::post('/login', [AuthController::class, 'login']);
});

// ─── Protected routes (token required) ───────────────────────────────────────
Route::prefix('v1/auth')->middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::post('/logout-all', [AuthController::class, 'logoutAll']);
    Route::get('/me', [AuthController::class, 'me']);
    Route::put('/profile', [AuthController::class, 'updateProfile']);
    Route::delete('/me', [AuthController::class, 'destroyAccount']);
});

Route::prefix('v1')->middleware('auth:sanctum')->group(function () {
    // ── READ-ONLY (all authenticated users) ──────────────────────
    Route::get('/announcements', [AnnouncementController::class, 'index'])->middleware('ability:announcements:read');
    Route::get('/announcements/{id}', [AnnouncementController::class, 'show'])->middleware('ability:announcements:read');
    Route::get('/events', [EventController::class, 'index'])->middleware('ability:events:read');
    Route::get('/events/{id}', [EventController::class, 'show'])->middleware('ability:events:read');
    Route::post('/events/{id}/rsvp', [EventController::class, 'rsvp'])->middleware('ability:events:rsvp');
    Route::get('/schedules', [ScheduleController::class, 'index'])->middleware('ability:schedule:read');
    Route::get('/notifications', [NotificationController::class, 'index'])->middleware('ability:notifications:read');
    Route::get('/notifications/{id}', [NotificationController::class, 'show'])->middleware('ability:notifications:read');
    Route::patch('/notifications/{id}/read', [NotificationController::class, 'markAsRead'])->middleware('ability:notifications:write');
    Route::delete('/notifications/{id}', [NotificationController::class, 'destroy'])->middleware('ability:notifications:write');
    Route::post('/chatbot', [ChatbotController::class, 'chat'])->middleware(['ability:chatbot:use', 'throttle:20,1']);
    Route::get('/chatbot/history', [ChatbotController::class, 'history'])->middleware('ability:chatbot:use');
    Route::get('/chatbot/info', [ChatbotController::class, 'info'])->middleware('ability:chatbot:use');
    Route::delete('/chatbot/history/{conversationId}', [ChatbotController::class, 'clearConversation'])->middleware('ability:chatbot:use');

    // ── ADMIN ONLY (announcements write) ─────────────────────────
    Route::middleware(EnsureIsAdmin::class)->group(function () {
        Route::post('/announcements', [AnnouncementController::class, 'store'])->middleware('ability:announcements:write');
        Route::put('/announcements/{id}', [AnnouncementController::class, 'update'])->middleware('ability:announcements:write');
        Route::delete('/announcements/{id}', [AnnouncementController::class, 'destroy'])->middleware('ability:announcements:write');
    });

    // ── FACULTY OR ADMIN (events write) ──────────────────────────
    Route::middleware(EnsureIsFaculty::class)->group(function () {
        Route::post('/events', [EventController::class, 'store'])->middleware('ability:events:write');
        Route::put('/events/{id}', [EventController::class, 'update'])->middleware('ability:events:write');
        Route::delete('/events/{id}', [EventController::class, 'destroy'])->middleware('ability:events:write');
    });
});

// ─── Module 15 Students CRUD (protected by Sanctum) ──────────────────────────
Route::middleware('auth:sanctum')->group(function () {
    Route::apiResource('students', StudentController::class);
});
