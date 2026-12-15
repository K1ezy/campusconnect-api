<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\ChatbotMessage;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ChatbotController extends Controller
{
    use ApiResponseTrait;

    /**
     * POST /api/v1/chatbot
     * Process student AI query and log interaction to chatbot_messages table.
     */
    public function chat(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'message' => 'required|string',
            'conversation_id' => 'nullable|string|max:255',
        ]);

        $reply = 'Hello! I am CampusBot. How can I assist you with your campus queries today?';
        $conversationId = $validated['conversation_id'] ?? ('conv_'.uniqid());

        $record = null;
        if ($request->user()) {
            $record = ChatbotMessage::create([
                'user_id' => $request->user()->id,
                'message' => $validated['message'],
                'response' => $reply,
                'conversation_id' => $conversationId,
                'tokens_used' => 25,
            ]);
        }

        return $this->successResponse([
            'id' => $record?->id,
            'conversation_id' => $conversationId,
            'query' => $validated['message'],
            'reply' => $reply,
        ], 'Chatbot response generated.');
    }
}
