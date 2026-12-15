<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\ChatbotMessage;
use App\Services\AiChatService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ChatbotController extends Controller
{
    use ApiResponseTrait;

    public function __construct(private readonly AiChatService $aiChat) {}

    public function info(): JsonResponse
    {
        return $this->successResponse(
            $this->aiChat->providerInfo(),
            'AI assistant info retrieved.'
        );
    }

    public function chat(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'message' => ['required', 'string', 'max:1000'],
            'conversation_id' => ['nullable', 'string', 'max:100'],
        ]);

        $user = $request->user();
        $conversationId = $validated['conversation_id'] ?? uniqid('conv_', true);

        $history = ChatbotMessage::where('user_id', $user->id)
            ->where('conversation_id', $conversationId)
            ->orderByDesc('id')
            ->limit(6)
            ->get(['message', 'response'])
            ->reverse()
            ->map(fn ($row) => [
                'message' => $row->message,
                'response' => $row->response,
            ])
            ->values()
            ->all();

        $result = $this->aiChat->reply($user, $validated['message'], $history);

        $record = ChatbotMessage::create([
            'user_id' => $user->id,
            'message' => $validated['message'],
            'response' => $result['reply'],
            'conversation_id' => $conversationId,
            'tokens_used' => $result['tokens_used'],
        ]);

        return $this->successResponse([
            'id' => $record->id,
            'conversation_id' => $conversationId,
            'user_message' => $record->message,
            'bot_response' => $record->response,
            'bot_name' => 'Campus',
            'response_at' => $record->created_at->toDateTimeString(),
            'powered_by' => $result['powered_by'],
            'provider' => $result['provider'],
            'model' => $result['model'],
            'tokens_used' => $result['tokens_used'],
            'blocked' => $result['blocked'],
            'ai_disclaimer' => $result['ai_disclaimer'],
            'suggestions' => $result['suggestions'],
        ], 'Response generated.');
    }

    public function history(Request $request): JsonResponse
    {
        $messages = ChatbotMessage::where('user_id', $request->user()->id)
            ->orderByDesc('created_at')
            ->limit(50)
            ->get();

        return $this->successResponse($messages, 'Chat history retrieved.');
    }

    public function clearConversation(Request $request, string $conversationId): JsonResponse
    {
        $deleted = ChatbotMessage::where('user_id', $request->user()->id)
            ->where('conversation_id', $conversationId)
            ->delete();

        return $this->successResponse([
            'conversation_id' => $conversationId,
            'deleted_count' => $deleted,
        ], 'Conversation history cleared.');
    }
}
