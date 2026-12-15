<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ChatbotController extends Controller
{
    use ApiResponseTrait;

    /**
     * POST /api/v1/chatbot
     */
    public function chat(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'message' => 'required|string',
        ]);

        return $this->successResponse([
            'query' => $validated['message'],
            'reply' => 'Hello! I am CampusBot. How can I assist you with your campus queries today?',
        ], 'Chatbot response generated.');
    }
}
