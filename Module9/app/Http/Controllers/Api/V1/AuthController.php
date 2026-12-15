<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AuthController extends Controller
{
    use ApiResponseTrait;

    /**
     * POST /api/v1/auth/register
     */
    public function register(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'email' => 'required|string|email|max:255',
            'password' => 'required|string|min:8',
        ]);

        return $this->successResponse([
            'user' => [
                'id' => 1,
                'name' => $validated['name'],
                'email' => $validated['email'],
            ],
            'token' => 'sample_personal_access_token',
        ], 'Registration successful.', 201);
    }

    /**
     * POST /api/v1/auth/login
     */
    public function login(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => 'required|string|email',
            'password' => 'required|string',
        ]);

        return $this->successResponse([
            'user' => [
                'id' => 1,
                'name' => 'Campus Student',
                'email' => $validated['email'],
            ],
            'token' => 'sample_personal_access_token',
        ], 'Login successful.');
    }

    /**
     * POST /api/v1/auth/logout
     */
    public function logout(Request $request): JsonResponse
    {
        return $this->successResponse(null, 'Logged out successfully.');
    }

    /**
     * GET /api/v1/auth/me
     */
    public function me(Request $request): JsonResponse
    {
        return $this->successResponse([
            'id' => 1,
            'name' => 'Campus Student',
            'email' => 'student@campusconnect.edu',
        ], 'User profile retrieved successfully.');
    }
}
