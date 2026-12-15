<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rules\Password;

class AuthController extends Controller
{
    use ApiResponseTrait;

    /**
     * POST /api/v1/auth/register
     * Register a new user with validation, password hashing, and token generation.
     */
    public function register(Request $request): JsonResponse
    {
        // Step 1: Validate all incoming fields
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'email' => [
                'required',
                'string',
                'email',
                'max:255',
                'unique:users,email',
            ],
            'password' => ['required', 'confirmed', Password::min(8)],
            'student_id' => ['nullable', 'string', 'max:20'],
        ]);

        // Step 2: Create the user with a hashed password
        $user = User::create([
            'name' => $validated['name'],
            'email' => $validated['email'],
            'password' => Hash::make($validated['password']),
            'student_id' => $validated['student_id'] ?? null,
            'role' => 'student', // new registrations are always students
        ]);

        // Step 3: Create a Sanctum token for the new user
        $token = $user->createToken('campusconnect-mobile', $this->tokenAbilities($user))->plainTextToken;

        // Step 4: Return 201 Created with user data + token
        return $this->createdResponse(
            [
                'user' => $this->formatUser($user),
                'token' => $token,
                'token_type' => 'Bearer',
            ],
            'Account created successfully. Welcome to CampusConnect!'
        );
    }

    /**
     * POST /api/v1/auth/register-admin
     * Allow an authenticated administrator to create another administrator account.
     */
    public function registerAdmin(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'email' => [
                'required',
                'string',
                'email',
                'max:255',
                'unique:users,email',
            ],
            'password' => ['required', 'confirmed', Password::min(8)],
        ]);

        $admin = User::create([
            'name' => $validated['name'],
            'email' => $validated['email'],
            'password' => Hash::make($validated['password']),
            'student_id' => null,
            'role' => 'admin',
        ]);

        return $this->createdResponse(
            ['user' => $this->formatUser($admin)],
            'Administrator account created successfully.'
        );
    }

    /**
     * POST /api/v1/auth/login
     * Secure login with credential verification and single-session token enforcement.
     */
    public function login(Request $request): JsonResponse
    {
        // Step 1: Validate incoming credentials
        $validated = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
        ]);

        // Step 2: Find the user by email
        $user = User::where('email', $validated['email'])->first();

        // Step 3: Verify credentials
        // IMPORTANT: check $user is not null BEFORE calling Hash::check()
        if (! $user || ! Hash::check($validated['password'], $user->password)) {
            return $this->errorResponse(
                'Invalid credentials. Please check your email and password.',
                401
            );
        }

        // Step 4: Revoke all existing tokens (single-session enforcement)
        $user->tokens()->delete();

        // Step 5: Issue a new token
        $token = $user->createToken('campusconnect-mobile', $this->tokenAbilities($user))->plainTextToken;

        // Step 6: Return success with user data and token
        return $this->successResponse(
            [
                'user' => $this->formatUser($user),
                'token' => $token,
                'token_type' => 'Bearer',
            ],
            "Login successful. Welcome back, {$user->name}!"
        );
    }

    /**
     * POST /api/v1/auth/logout
     * Single-device logout: Revoke only the token used in this request.
     */
    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return $this->successResponse(
            null,
            'Logged out successfully. Your session has been ended.'
        );
    }

    /**
     * POST /api/v1/auth/logout-all
     * All-devices logout: Revoke all tokens for this user.
     */
    public function logoutAll(Request $request): JsonResponse
    {
        $count = $request->user()->tokens()->count();
        $request->user()->tokens()->delete();

        return $this->successResponse(
            null,
            "Logged out from {$count} device(s) successfully."
        );
    }

    /**
     * GET /api/v1/auth/me
     * Return authenticated user profile.
     */
    public function me(Request $request): JsonResponse
    {
        return $this->successResponse(
            $this->formatUser($request->user()),
            'Profile retrieved successfully.'
        );
    }

    /**
     * PUT /api/v1/auth/profile
     * Update authenticated user profile fields.
     */
    public function updateProfile(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'student_id' => ['sometimes', 'nullable', 'string', 'max:20'],
        ]);

        $user->update($validated);

        return $this->successResponse(
            $this->formatUser($user->fresh()),
            'Profile updated successfully.'
        );
    }

    /**
     * DELETE /api/v1/auth/me
     * Optional utility: delete current user account.
     */
    public function destroyAccount(Request $request): JsonResponse
    {
        $user = $request->user();
        $name = $user->name;
        $user->tokens()->delete();
        $user->delete();

        return $this->successResponse(null, "User account '{$name}' deleted successfully.");
    }

    /**
     * Helper method to format user object safely without exposing sensitive fields.
     */
    private function formatUser(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'student_id' => $user->student_id,
            'role' => $user->role,
            'created_at' => $user->created_at ? $user->created_at->toDateTimeString() : null,
            'updated_at' => $user->updated_at ? $user->updated_at->toDateTimeString() : null,
        ];
    }

    /** @return array<int, string> */
    private function tokenAbilities(User $user): array
    {
        if ($user->isAdmin()) {
            return ['*'];
        }

        $abilities = [
            'announcements:read',
            'events:read',
            'events:rsvp',
            'notifications:read',
            'notifications:write',
            'chatbot:use',
        ];

        if ($user->isFaculty()) {
            $abilities[] = 'events:write';
        } else {
            $abilities[] = 'schedule:read';
        }

        return $abilities;
    }
}
