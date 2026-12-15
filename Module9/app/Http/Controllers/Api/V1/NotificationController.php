<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    use ApiResponseTrait;

    /**
     * GET /api/v1/notifications
     */
    public function index(): JsonResponse
    {
        $notifications = [
            [
                'id' => 1,
                'title' => 'Grade Submitted',
                'message' => 'Your CS323 midterm grade has been posted.',
                'read' => false,
                'created_at' => now()->subDay()->toDateTimeString(),
            ],
            [
                'id' => 2,
                'title' => 'Event Reminder',
                'message' => 'Annual Hackathon starts in 3 days!',
                'read' => true,
                'created_at' => now()->subDays(2)->toDateTimeString(),
            ],
        ];

        return $this->successResponse($notifications, 'Notifications retrieved successfully.');
    }

    /**
     * PATCH /api/v1/notifications/{id}/read
     */
    public function markAsRead(Request $request, string $id): JsonResponse
    {
        return $this->successResponse([
            'id' => (int) $id,
            'read' => true,
        ], 'Notification marked as read.');
    }
}
