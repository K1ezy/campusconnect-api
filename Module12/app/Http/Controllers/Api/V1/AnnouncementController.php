<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Announcement;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AnnouncementController extends Controller
{
    use ApiResponseTrait;

    /**
     * GET /api/v1/announcements
     * Return list of active announcements, with optional category and pinned filters.
     */
    public function index(Request $request): JsonResponse
    {
        $query = Announcement::with('user:id,name,role') // eager load
            ->active(); // scope filter

        if ($request->has('category')) {
            $query->byCategory($request->query('category'));
        }

        if ($request->boolean('pinned')) {
            $query->pinned();
        }

        $announcements = $query
            ->orderByDesc('is_pinned') // pinned first
            ->orderByDesc('created_at') // newest first
            ->get();

        return $this->successResponse($announcements, 'Announcements retrieved.');
    }

    /**
     * POST /api/v1/announcements
     * Create real DB record with authenticated user.
     */
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user || ! $user->isAdmin()) {
            return $this->forbiddenResponse('Administrator access required. You do not have permission to perform this action.');
        }

        if ($request->has('priority') && is_string($request->priority)) {
            $request->merge(['priority' => strtolower($request->priority)]);
        }

        $validated = $request->validate([
            'title' => 'required|string|max:255',
            'body' => 'required|string',
            'category' => 'required|string|max:100',
            'priority' => 'nullable|in:low,medium,high',
            'is_pinned' => 'nullable|boolean',
            'expires_at' => 'nullable|date|after:now',
        ]);

        $announcement = Announcement::create([
            'user_id' => $user->id, // authenticated user
            ...$validated, // spread validated fields
        ]);

        $announcement->load('user:id,name,role');

        return $this->createdResponse($announcement, 'Announcement created successfully.');
    }

    /**
     * GET /api/v1/announcements/{id}
     * Find one announcement by ID with eager loaded user details.
     */
    public function show(string $id): JsonResponse
    {
        $ann = Announcement::with('user:id,name,role')->find($id);

        if (! $ann) {
            return $this->notFoundResponse('Announcement');
        }

        return $this->successResponse($ann, 'Announcement retrieved.');
    }

    /**
     * PUT/PATCH /api/v1/announcements/{id}
     * Update real DB record.
     */
    public function update(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if (! $user || ! $user->isAdmin()) {
            return $this->forbiddenResponse('Administrator access required. You do not have permission to perform this action.');
        }

        $ann = Announcement::find($id);

        if (! $ann) {
            return $this->notFoundResponse('Announcement');
        }

        if ($request->has('priority') && is_string($request->priority)) {
            $request->merge(['priority' => strtolower($request->priority)]);
        }

        $validated = $request->validate([
            'title' => 'sometimes|string|max:255',
            'body' => 'sometimes|string',
            'category' => 'sometimes|string|max:100',
            'priority' => 'sometimes|in:low,medium,high',
            'is_pinned' => 'sometimes|boolean',
            'expires_at' => 'sometimes|nullable|date',
        ]);

        $ann->update($validated);
        $ann->load('user:id,name,role');

        return $this->successResponse($ann, 'Announcement updated.');
    }

    /**
     * DELETE /api/v1/announcements/{id}
     * Delete real DB record.
     */
    public function destroy(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if (! $user || ! $user->isAdmin()) {
            return $this->forbiddenResponse('Administrator access required. You do not have permission to perform this action.');
        }

        $ann = Announcement::find($id);

        if (! $ann) {
            return $this->notFoundResponse('Announcement');
        }

        $title = $ann->title;
        $ann->delete();

        return $this->successResponse(null, "\"{$title}\" deleted.");
    }
}
