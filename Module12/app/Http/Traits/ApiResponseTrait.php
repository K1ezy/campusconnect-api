<?php

namespace App\Http\Traits;

use Illuminate\Http\JsonResponse;

trait ApiResponseTrait
{
    /**
     * Return a successful JSON response.
     */
    protected function successResponse(
        mixed $data = null,
        string $message = 'Success',
        int $statusCode = 200
    ): JsonResponse {
        $response = [
            'success' => true,
            'message' => $message,
        ];

        if (! is_null($data)) {
            $response['data'] = $data;
        }

        return response()->json($response, $statusCode);
    }

    /**
     * Return a created (201) JSON response.
     */
    protected function createdResponse(
        mixed $data = null,
        string $message = 'Resource created successfully.'
    ): JsonResponse {
        return $this->successResponse($data, $message, 201);
    }

    /**
     * Return an error JSON response.
     */
    protected function errorResponse(
        string $message = 'An error occurred.',
        int $statusCode = 400,
        mixed $errors = null
    ): JsonResponse {
        $response = [
            'success' => false,
            'message' => $message,
        ];

        if (! is_null($errors)) {
            $response['errors'] = $errors;
        }

        return response()->json($response, $statusCode);
    }

    /**
     * Return a not found response.
     */
    protected function notFoundResponse(string $resource = 'Resource'): JsonResponse
    {
        return $this->errorResponse("{$resource} not found.", 404);
    }

    /**
     * Return a forbidden (403) JSON response.
     */
    protected function forbiddenResponse(
        string $message = 'Forbidden.',
        mixed $errors = null
    ): JsonResponse {
        return $this->errorResponse($message, 403, $errors);
    }

    /**
     * Return an unauthorized (401) JSON response.
     */
    protected function unauthorizedResponse(
        string $message = 'Unauthorized.',
        mixed $errors = null
    ): JsonResponse {
        return $this->errorResponse($message, 401, $errors);
    }
}
