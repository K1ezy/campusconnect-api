<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class EventController extends Controller
{
    use ApiResponseTrait;

    /**
     * GET /api/v1/events
     */
    public function index(): JsonResponse
    {
        $events = [
            [
                'id' => 1,
                'title' => 'Annual Hackathon 2026',
                'description' => 'A 48-hour coding marathon open to all students.',
                'date' => '2026-11-15 09:00:00',
                'location' => 'Main Gymnasium',
            ],
            [
                'id' => 2,
                'title' => 'Tech Career Fair',
                'description' => 'Connect with hiring managers and industry leaders.',
                'date' => '2026-11-20 10:00:00',
                'location' => 'University Auditorium',
            ],
        ];

        return $this->successResponse($events, 'Events retrieved successfully.');
    }

    /**
     * POST /api/v1/events
     */
    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'title' => 'required|string|max:255',
            'description' => 'required|string',
            'date' => 'required|string',
            'location' => 'required|string',
        ]);

        $newEvent = array_merge(['id' => 3], $validated);

        return $this->successResponse($newEvent, 'Event created successfully.', 201);
    }

    /**
     * GET /api/v1/events/{event}
     */
    public function show(string $id): JsonResponse
    {
        if ((int) $id !== 1) {
            return $this->notFoundResponse('Event');
        }

        return $this->successResponse([
            'id' => 1,
            'title' => 'Annual Hackathon 2026',
            'description' => 'A 48-hour coding marathon open to all students.',
            'date' => '2026-11-15 09:00:00',
            'location' => 'Main Gymnasium',
        ], 'Event retrieved successfully.');
    }

    /**
     * PUT/PATCH /api/v1/events/{event}
     */
    public function update(Request $request, string $id): JsonResponse
    {
        return $this->successResponse(null, 'Event updated successfully.');
    }

    /**
     * DELETE /api/v1/events/{event}
     */
    public function destroy(string $id): JsonResponse
    {
        return $this->successResponse(null, "Event #{$id} deleted successfully.");
    }

    /**
     * POST /api/v1/events/{event}/rsvp
     */
    public function rsvp(Request $request, string $id): JsonResponse
    {
        return $this->successResponse([
            'event_id' => (int) $id,
            'status' => 'confirmed',
        ], 'RSVP submitted successfully.');
    }
}
