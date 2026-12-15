<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Event;
use App\Models\EventRsvp;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class EventController extends Controller
{
    use ApiResponseTrait;

    /**
     * GET /api/v1/events
     * Retrieve all events with organizer details.
     */
    public function index(Request $request): JsonResponse
    {
        $query = Event::with('organizer:id,name,email,role');

        if ($request->has('category')) {
            $query->where('category', $request->query('category'));
        }

        if ($request->boolean('upcoming')) {
            $query->upcoming();
        }

        $events = $query->orderBy('date')->orderBy('time_start')->get();

        return $this->successResponse($events, 'Events retrieved successfully.');
    }

    /**
     * POST /api/v1/events
     * Create a new event.
     */
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user || (! $user->isAdmin() && ! $user->isFaculty())) {
            return $this->forbiddenResponse('Faculty or administrator access required.');
        }

        $validated = $request->validate([
            'title' => 'required|string|max:255',
            'description' => 'required|string',
            'location' => 'required|string|max:255',
            'date' => 'required|date',
            'time_start' => 'required',
            'time_end' => 'required',
            'category' => 'required|string|max:100',
            'status' => 'nullable|in:upcoming,ongoing,past,cancelled',
            'capacity' => 'nullable|integer|min:1',
            'is_free' => 'nullable|boolean',
            'contact_email' => 'nullable|email',
            'image_url' => 'nullable|string',
            'registration_deadline' => 'nullable|date',
        ]);

        if (isset($validated['date']) && ($d = strtotime($validated['date'])) !== false) {
            $validated['date'] = date('Y-m-d', $d);
        }
        if (isset($validated['time_start']) && ($ts = strtotime($validated['time_start'])) !== false) {
            $validated['time_start'] = date('H:i:s', $ts);
        }
        if (isset($validated['time_end']) && ($te = strtotime($validated['time_end'])) !== false) {
            $validated['time_end'] = date('H:i:s', $te);
        }

        $event = Event::create([
            'user_id' => $request->user()->id,
            ...$validated,
        ]);

        $event->load('organizer:id,name,email,role');

        return $this->createdResponse($event, 'Event created successfully.');
    }

    /**
     * GET /api/v1/events/{id}
     * Retrieve a specific event.
     */
    public function show(string $id): JsonResponse
    {
        $event = Event::with(['organizer:id,name,email,role', 'attendees:id,name,email'])->find($id);

        if (! $event) {
            return $this->notFoundResponse('Event');
        }

        return $this->successResponse($event, 'Event retrieved successfully.');
    }

    /**
     * PUT/PATCH /api/v1/events/{id}
     * Update an event.
     */
    public function update(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if (! $user || (! $user->isAdmin() && ! $user->isFaculty())) {
            return $this->forbiddenResponse('Faculty or administrator access required.');
        }

        $event = Event::find($id);

        if (! $event) {
            return $this->notFoundResponse('Event');
        }

        $validated = $request->validate([
            'title' => 'sometimes|string|max:255',
            'description' => 'sometimes|string',
            'location' => 'sometimes|string|max:255',
            'date' => 'sometimes|date',
            'time_start' => 'sometimes',
            'time_end' => 'sometimes',
            'category' => 'sometimes|string|max:100',
            'status' => 'sometimes|in:upcoming,ongoing,past,cancelled',
            'capacity' => 'sometimes|integer|min:1',
            'is_free' => 'sometimes|boolean',
            'contact_email' => 'sometimes|nullable|email',
            'image_url' => 'sometimes|nullable|string',
            'registration_deadline' => 'sometimes|nullable|date',
        ]);

        if (isset($validated['date']) && ($d = strtotime($validated['date'])) !== false) {
            $validated['date'] = date('Y-m-d', $d);
        }
        if (isset($validated['time_start']) && ($ts = strtotime($validated['time_start'])) !== false) {
            $validated['time_start'] = date('H:i:s', $ts);
        }
        if (isset($validated['time_end']) && ($te = strtotime($validated['time_end'])) !== false) {
            $validated['time_end'] = date('H:i:s', $te);
        }

        $event->update($validated);
        $event->load('organizer:id,name,email,role');

        return $this->successResponse($event, 'Event updated successfully.');
    }

    /**
     * DELETE /api/v1/events/{id}
     * Delete an event.
     */
    public function destroy(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if (! $user || (! $user->isAdmin() && ! $user->isFaculty())) {
            return $this->forbiddenResponse('Faculty or administrator access required.');
        }

        $event = Event::find($id);

        if (! $event) {
            return $this->notFoundResponse('Event');
        }

        $title = $event->title;
        $event->delete();

        return $this->successResponse(null, "\"{$title}\" deleted.");
    }

    /**
     * POST /api/v1/events/{id}/rsvp
     * RSVP to an event with duplicate prevention and capacity check.
     */
    public function rsvp(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if ($user->isAdmin()) {
            return $this->forbiddenResponse('Only students and faculty can RSVP to events.');
        }

        $event = Event::find($id);

        if (! $event) {
            return $this->notFoundResponse('Event');
        }

        // Check for existing RSVP (prevents duplicates)
        $existing = EventRsvp::where('user_id', $user->id)
            ->where('event_id', $event->id)
            ->first();

        if ($existing) {
            return $this->errorResponse('Already RSVPed to this event.', 409);
        }

        // Check capacity
        if ($event->is_full) {
            return $this->errorResponse('Event is fully booked.', 409);
        }

        // Create real RSVP record in event_rsvps table
        $rsvp = EventRsvp::create([
            'user_id' => $user->id,
            'event_id' => $event->id,
            'status' => 'confirmed',
            'rsvp_at' => now(),
        ]);

        return $this->createdResponse([
            'rsvp_id' => $rsvp->id,
            'event_title' => $event->title,
            'event_date' => $event->date->toDateString(),
            'user_name' => $user->name,
            'status' => 'confirmed',
        ], "RSVP confirmed for \"{$event->title}\".");
    }
}
