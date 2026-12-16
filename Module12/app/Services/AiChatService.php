<?php

namespace App\Services;

use App\Models\Announcement;
use App\Models\Event;
use App\Models\Schedule;
use App\Models\Student;
use App\Models\User;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class AiChatService
{
    public const DISCLAIMER = 'AI responses may be inaccurate. Verify official deadlines, grades, and policies with NEMSU offices.';

    private ?string $lastUpstreamError = null;

    /**
     * Public provider metadata (never exposes API keys).
     *
     * @return array<string, mixed>
     */
    public function providerInfo(): array
    {
        $provider = $this->configuredProvider();
        $model = $this->configuredModel($provider);
        $liveEnabled = $this->isLiveAiEnabled($provider);

        return [
            'provider' => $liveEnabled ? $provider : 'rule_based',
            'configured_provider' => $provider,
            'model' => $liveEnabled ? $model : null,
            'live_ai_enabled' => $liveEnabled,
            'api_key_stored_server_side' => true,
            'disclaimer' => self::DISCLAIMER,
            'ethical_guidelines' => [
                'Academic integrity: I can explain concepts and help you study, not complete graded exams or plagiarize work.',
                'Privacy protection: I never disclose other students\' personal records, grades, or passwords.',
                'Security: AI API keys stay strictly on the Laravel backend and are never embedded in the Flutter app.',
                'Transparency: Always verify official announcements, enrollment dates, and grades with campus offices.',
            ],
            'prompt_templates' => [
                [
                    'label' => 'Upcoming Events',
                    'prompt' => 'Summarize the upcoming campus events and tell me how to RSVP.',
                ],
                [
                    'label' => 'Latest Announcements',
                    'prompt' => 'What are the latest campus announcements I should know about?',
                ],
                [
                    'label' => 'Enrollment Checklist',
                    'prompt' => 'Give me a concise step-by-step checklist for campus enrollment.',
                ],
                [
                    'label' => 'Study Plan',
                    'prompt' => 'Help me build a realistic 1-week study plan for my upcoming midterm exams.',
                ],
            ],
        ];
    }

    /**
     * Generate a campus assistant reply using guardrails + Gemini/OpenAI + rule-based fallback.
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>
     */
    public function reply(User $user, string $message, array $history = []): array
    {
        $this->lastUpstreamError = null;

        $guardrail = $this->checkGuardrails($message);
        if ($guardrail !== null) {
            return [
                'reply' => $guardrail,
                'provider' => 'guardrail',
                'model' => null,
                'powered_by' => 'CampusConnect Safety & Ethics Guardrail',
                'tokens_used' => 0,
                'blocked' => true,
                'suggestions' => [
                    'Help me understand a course concept',
                    'What events are coming up?',
                    'How do I check my own schedule?',
                ],
                'ai_disclaimer' => self::DISCLAIMER,
            ];
        }

        $provider = $this->configuredProvider();
        $systemPrompt = $this->buildSystemPrompt($user);

        // Try configured primary provider first, then failover to any other configured cloud provider.
        $order = array_values(array_unique([
            $provider,
            'github',
            'openrouter',
            'groq',
            'deepseek',
            'gemini',
            'openai',
        ]));

        foreach ($order as $candidate) {
            if ($candidate === 'rule_based') {
                break;
            }
            if ($candidate === 'local' && $provider === 'local' && $this->hasLocalUrl()) {
                $result = $this->callLocalGemma($systemPrompt, $message, $history);
                if ($result !== null) {
                    return $result;
                }
                continue;
            }
            if ($this->hasKey($candidate)) {
                $result = match ($candidate) {
                    'github' => $this->callGitHubModels($systemPrompt, $message, $history),
                    'deepseek' => $this->callDeepSeek($systemPrompt, $message, $history),
                    'groq' => $this->callGroq($systemPrompt, $message, $history),
                    'openrouter' => $this->callOpenRouter($systemPrompt, $message, $history),
                    'gemini' => $this->callGemini($systemPrompt, $message, $history),
                    'openai' => $this->callOpenAi($systemPrompt, $message, $history),
                    default => null,
                };
                if ($result !== null) {
                    return $result;
                }
            }
        }

        $normalized = strtolower(trim($message));
        $poweredBy = $this->lastUpstreamError !== null
            ? "CampusConnect Live DB Assistant ({$provider} unavailable: {$this->lastUpstreamError})"
            : 'CampusConnect Live DB Assistant';

        return [
            'reply' => $this->ruleBasedResponse($user, $normalized),
            'provider' => 'rule_based',
            'model' => null,
            'powered_by' => $poweredBy,
            'tokens_used' => null,
            'blocked' => false,
            'suggestions' => $this->suggestions($normalized),
            'ai_disclaimer' => self::DISCLAIMER,
        ];
    }

    private function configuredProvider(): string
    {
        $provider = strtolower((string) config('services.ai.provider', 'local'));

        return in_array($provider, ['github', 'deepseek', 'groq', 'openrouter', 'local', 'gemini', 'openai', 'rule_based'], true)
            ? $provider
            : 'rule_based';
    }

    private function configuredModel(string $provider): ?string
    {
        return match ($provider) {
            'github' => (string) config('services.ai.github_model', 'openai/gpt-4o-mini'),
            'deepseek' => (string) config('services.ai.deepseek_model', 'deepseek-chat'),
            'groq' => (string) config('services.ai.groq_model', 'llama-3.3-70b-versatile'),
            'openrouter' => (string) config('services.ai.openrouter_model', 'openrouter/free'),
            'local' => (string) config('services.ai.local_model', 'gemma-4-E4B_q4_0-it'),
            'gemini' => (string) config('services.ai.gemini_model', 'gemini-2.5-flash'),
            'openai' => (string) config('services.ai.openai_model', 'gpt-4o-mini'),
            default => null,
        };
    }

    private function hasLocalUrl(): bool
    {
        $url = config('services.ai.local_url');

        return is_string($url) && trim($url) !== '';
    }

    private function hasKey(string $provider): bool
    {
        $key = match ($provider) {
            'github' => config('services.ai.github_models_token'),
            'deepseek' => config('services.ai.deepseek_api_key'),
            'groq' => config('services.ai.groq_api_key'),
            'openrouter' => config('services.ai.openrouter_api_key'),
            'gemini' => config('services.ai.gemini_api_key'),
            'openai' => config('services.ai.openai_api_key'),
            default => null,
        };

        return is_string($key) && trim($key) !== '';
    }

    private function isLiveAiEnabled(string $provider): bool
    {
        if ($provider === 'local') {
            return $this->hasLocalUrl();
        }

        return in_array($provider, ['github', 'deepseek', 'groq', 'openrouter', 'gemini', 'openai'], true) && $this->hasKey($provider);
    }

    /**
     * Check ethical & safety guardrails before invoking any LLM.
     */
    private function checkGuardrails(string $message): ?string
    {
        $lower = strtolower($message);

        $academicDishonesty = [
            'do my exam',
            'take my exam',
            'cheat on',
            'plagiarize',
            'write my graded',
            'bypass plagiarism',
        ];
        foreach ($academicDishonesty as $phrase) {
            if (str_contains($lower, $phrase)) {
                return 'I cannot help with cheating, plagiarism, or completing graded exams. I can help you understand the topic, outline study notes, or practice sample questions instead.';
            }
        }

        $privacyViolation = [
            "other student's grades",
            'other students grades',
            "another student's password",
            'leak student records',
            'dump all student emails',
            'steal password',
        ];
        foreach ($privacyViolation as $phrase) {
            if (str_contains($lower, $phrase)) {
                return 'I cannot access or share other students\' private records, grades, or credentials. Please contact the registrar or IT office for authorized requests.';
            }
        }

        return null;
    }

    /**
     * Build a structured system prompt grounded in live read-only campus context.
     */
    private function buildSystemPrompt(User $user): string
    {
        $announcements = Announcement::query()
            ->latest()
            ->limit(5)
            ->get(['title', 'category']);

        $events = Event::query()
            ->where('status', 'upcoming')
            ->orderBy('date')
            ->limit(5)
            ->get(['title', 'date', 'location']);

        $announcementLines = $announcements->isEmpty()
            ? '- None currently posted.'
            : $announcements->map(fn ($a) => "- [{$a->category}] {$a->title}")->implode("\n");

        $eventLines = $events->isEmpty()
            ? '- None currently scheduled.'
            : $events->map(fn ($e) => "- {$e->title} on {$e->date?->toDateString()} at {$e->location}")->implode("\n");

        $role = $user->role ?? 'student';

        return implode("\n", [
            'You are "Campus", the official AI assistant for NEMSU CampusConnect.',
            "You are speaking with {$user->name} (role: {$role}).",
            'Guidelines:',
            '1. Answer concisely and clearly using bullet points when helpful.',
            '2. Prioritize the live campus context below when answering about events or announcements.',
            '3. Never fabricate official deadlines, grades, or university policies; direct users to the registrar or appropriate office if unsure.',
            '4. Uphold academic integrity and protect student privacy—never share other users\' personal information.',
            '',
            'Latest Campus Announcements:',
            $announcementLines,
            '',
            'Upcoming Campus Events:',
            $eventLines,
        ]);
    }

    /**
     * Call GitHub Models free OpenAI-compatible inference API (uses a GitHub PAT with models:read).
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callGitHubModels(string $systemPrompt, string $message, array $history): ?array
    {
        $token = (string) config('services.ai.github_models_token');
        $model = (string) config('services.ai.github_model', 'openai/gpt-4o-mini');

        return $this->callOpenAiCompatible(
            url: 'https://models.github.ai/inference/chat/completions',
            model: $model,
            provider: 'github',
            poweredBy: "GitHub Models ({$model})",
            systemPrompt: $systemPrompt,
            message: $message,
            history: $history,
            apiKey: $token,
        );
    }

    /**
     * Call DeepSeek's OpenAI-compatible Chat Completions API.
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callDeepSeek(string $systemPrompt, string $message, array $history): ?array
    {
        $apiKey = (string) config('services.ai.deepseek_api_key');
        $model = (string) config('services.ai.deepseek_model', 'deepseek-chat');

        return $this->callOpenAiCompatible(
            url: 'https://api.deepseek.com/chat/completions',
            model: $model,
            provider: 'deepseek',
            poweredBy: "DeepSeek ({$model})",
            systemPrompt: $systemPrompt,
            message: $message,
            history: $history,
            apiKey: $apiKey,
        );
    }

    /**
     * Call Groq's free OpenAI-compatible Chat Completions API.
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callGroq(string $systemPrompt, string $message, array $history): ?array
    {
        $apiKey = (string) config('services.ai.groq_api_key');
        $model = (string) config('services.ai.groq_model', 'llama-3.3-70b-versatile');

        return $this->callOpenAiCompatible(
            url: 'https://api.groq.com/openai/v1/chat/completions',
            model: $model,
            provider: 'groq',
            poweredBy: "Groq ({$model})",
            systemPrompt: $systemPrompt,
            message: $message,
            history: $history,
            apiKey: $apiKey,
        );
    }

    /**
     * Call OpenRouter's free OpenAI-compatible Chat Completions API.
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callOpenRouter(string $systemPrompt, string $message, array $history): ?array
    {
        $apiKey = (string) config('services.ai.openrouter_api_key');
        $model = (string) config('services.ai.openrouter_model', 'meta-llama/llama-3.3-70b-instruct:free');

        return $this->callOpenAiCompatible(
            url: 'https://openrouter.ai/api/v1/chat/completions',
            model: $model,
            provider: 'openrouter',
            poweredBy: "OpenRouter ({$model})",
            systemPrompt: $systemPrompt,
            message: $message,
            history: $history,
            apiKey: $apiKey,
            extraHeaders: [
                'HTTP-Referer' => (string) config('app.url', 'https://campusconnect.app'),
                'X-Title' => 'CampusConnect',
            ],
        );
    }

    /**
     * Call a local OpenAI-compatible server (e.g. llama-server running Gemma 4).
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callLocalGemma(string $systemPrompt, string $message, array $history): ?array
    {
        $url = (string) config('services.ai.local_url', 'http://127.0.0.1:8091/v1/chat/completions');
        $model = (string) config('services.ai.local_model', 'gemma-4-E4B_q4_0-it');

        return $this->callOpenAiCompatible(
            url: $url,
            model: $model,
            provider: 'local',
            poweredBy: "Local Gemma 4 ({$model})",
            systemPrompt: $systemPrompt,
            message: $message,
            history: $history,
        );
    }

    /**
     * Shared helper for OpenAI-compatible Chat Completions endpoints (Groq, OpenRouter, Local Gemma 4, OpenAI).
     *
     * @param  array<int, array{message: string, response: string}>  $history
     * @param  array<string, string>  $extraHeaders
     * @return array<string, mixed>|null
     */
    private function callOpenAiCompatible(
        string $url,
        string $model,
        string $provider,
        string $poweredBy,
        string $systemPrompt,
        string $message,
        array $history,
        ?string $apiKey = null,
        array $extraHeaders = [],
    ): ?array {
        $timeout = (int) config('services.ai.timeout', 60);

        $messages = [
            ['role' => 'system', 'content' => $systemPrompt],
        ];
        foreach ($history as $turn) {
            $messages[] = ['role' => 'user', 'content' => $turn['message']];
            $messages[] = ['role' => 'assistant', 'content' => $turn['response']];
        }
        $messages[] = ['role' => 'user', 'content' => $message];

        try {
            $client = Http::timeout($timeout)->acceptJson();
            if ($apiKey !== null && trim($apiKey) !== '') {
                $client = $client->withToken($apiKey);
            }
            if ($extraHeaders !== []) {
                $client = $client->withHeaders($extraHeaders);
            }

            $response = $client->post($url, [
                'model' => $model,
                'messages' => $messages,
                'temperature' => 0.4,
                'max_tokens' => 512,
            ]);

            if (! $response->successful()) {
                $errDetail = (string) (data_get($response->json(), 'error.message')
                    ?? data_get($response->json(), 'message')
                    ?? '');
                $shortErr = $errDetail !== '' ? ': '.mb_substr(trim($errDetail), 0, 80) : '';
                $this->lastUpstreamError = "HTTP {$response->status()}{$shortErr}";
                Log::warning("{$provider} AI request failed", [
                    'status' => $response->status(),
                    'detail' => $shortErr,
                ]);

                return null;
            }

            $json = $response->json();
            $text = data_get($json, 'choices.0.message.content');
            if (! is_string($text) || trim($text) === '') {
                return null;
            }

            $tokens = data_get($json, 'usage.total_tokens');

            return [
                'reply' => trim($text),
                'provider' => $provider,
                'model' => $model,
                'powered_by' => $poweredBy,
                'tokens_used' => is_numeric($tokens) ? (int) $tokens : null,
                'blocked' => false,
                'suggestions' => $this->suggestions(strtolower($message)),
                'ai_disclaimer' => self::DISCLAIMER,
            ];
        } catch (Throwable $e) {
            Log::warning("{$provider} AI exception", ['error' => $e->getMessage()]);

            return null;
        }
    }

    /**
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callGemini(string $systemPrompt, string $message, array $history): ?array
    {
        $apiKey = (string) config('services.ai.gemini_api_key');
        $model = (string) config('services.ai.gemini_model', 'gemini-2.5-flash');
        $timeout = (int) config('services.ai.timeout', 20);

        $contents = [];
        foreach ($history as $turn) {
            $contents[] = ['role' => 'user', 'parts' => [['text' => $turn['message']]]];
            $contents[] = ['role' => 'model', 'parts' => [['text' => $turn['response']]]];
        }
        $contents[] = ['role' => 'user', 'parts' => [['text' => $message]]];

        try {
            $response = Http::timeout($timeout)
                ->withHeaders([
                    'x-goog-api-key' => $apiKey,
                    'Content-Type' => 'application/json',
                ])
                ->post("https://generativelanguage.googleapis.com/v1beta/models/{$model}:generateContent", [
                    'system_instruction' => [
                        'parts' => [['text' => $systemPrompt]],
                    ],
                    'contents' => $contents,
                    'generationConfig' => [
                        'temperature' => 0.4,
                        'maxOutputTokens' => 512,
                    ],
                ]);

            if (! $response->successful()) {
                $this->lastUpstreamError = "HTTP {$response->status()}";
                Log::warning('Gemini API request failed', ['status' => $response->status()]);

                return null;
            }

            $json = $response->json();
            $text = data_get($json, 'candidates.0.content.parts.0.text');
            if (! is_string($text) || trim($text) === '') {
                return null;
            }

            $tokens = data_get($json, 'usageMetadata.totalTokenCount');

            return [
                'reply' => trim($text),
                'provider' => 'gemini',
                'model' => $model,
                'powered_by' => "Google Gemini ({$model})",
                'tokens_used' => is_numeric($tokens) ? (int) $tokens : null,
                'blocked' => false,
                'suggestions' => $this->suggestions(strtolower($message)),
                'ai_disclaimer' => self::DISCLAIMER,
            ];
        } catch (Throwable $e) {
            Log::warning('Gemini API exception', ['error' => $e->getMessage()]);

            return null;
        }
    }

    /**
     * @param  array<int, array{message: string, response: string}>  $history
     * @return array<string, mixed>|null
     */
    private function callOpenAi(string $systemPrompt, string $message, array $history): ?array
    {
        $apiKey = (string) config('services.ai.openai_api_key');
        $model = (string) config('services.ai.openai_model', 'gpt-4o-mini');
        $timeout = (int) config('services.ai.timeout', 20);

        $messages = [
            ['role' => 'system', 'content' => $systemPrompt],
        ];
        foreach ($history as $turn) {
            $messages[] = ['role' => 'user', 'content' => $turn['message']];
            $messages[] = ['role' => 'assistant', 'content' => $turn['response']];
        }
        $messages[] = ['role' => 'user', 'content' => $message];

        try {
            $response = Http::timeout($timeout)
                ->withToken($apiKey)
                ->post('https://api.openai.com/v1/chat/completions', [
                    'model' => $model,
                    'messages' => $messages,
                    'temperature' => 0.4,
                    'max_tokens' => 512,
                ]);

            if (! $response->successful()) {
                $this->lastUpstreamError = "HTTP {$response->status()}";
                Log::warning('OpenAI API request failed', ['status' => $response->status()]);

                return null;
            }

            $json = $response->json();
            $text = data_get($json, 'choices.0.message.content');
            if (! is_string($text) || trim($text) === '') {
                return null;
            }

            $tokens = data_get($json, 'usage.total_tokens');

            return [
                'reply' => trim($text),
                'provider' => 'openai',
                'model' => $model,
                'powered_by' => "OpenAI ({$model})",
                'tokens_used' => is_numeric($tokens) ? (int) $tokens : null,
                'blocked' => false,
                'suggestions' => $this->suggestions(strtolower($message)),
                'ai_disclaimer' => self::DISCLAIMER,
            ];
        } catch (Throwable $e) {
            Log::warning('OpenAI API exception', ['error' => $e->getMessage()]);

            return null;
        }
    }

    private function ruleBasedResponse(User $user, string $message): string
    {
        if (str_contains($message, 'event') || str_contains($message, 'activity') || str_contains($message, 'rsvp') || str_contains($message, 'upcoming')) {
            $events = Event::query()
                ->where('status', 'upcoming')
                ->orderBy('date')
                ->limit(5)
                ->get(['title', 'date', 'location']);

            if ($events->isNotEmpty()) {
                $lines = $events->map(
                    fn ($e) => "• {$e->title} — {$e->date?->toDateString()} at {$e->location}"
                )->implode("\n");

                return "Here are the upcoming campus events:\n{$lines}\n\nYou can RSVP directly from the Events section in CampusConnect.";
            }

            return 'Upcoming events are in the Events section. RSVP directly from the app!';
        }

        if (str_contains($message, 'announcement') || str_contains($message, 'news') || str_contains($message, 'notice') || str_contains($message, 'update')) {
            $announcements = Announcement::query()
                ->latest()
                ->limit(5)
                ->get(['title', 'category']);

            if ($announcements->isNotEmpty()) {
                $lines = $announcements->map(
                    fn ($a) => "• [{$a->category}] {$a->title}"
                )->implode("\n");

                return "Latest campus announcements:\n{$lines}";
            }

            return 'Check the Announcements tab for the latest official campus notices.';
        }

        if (str_contains($message, 'schedule') || str_contains($message, 'class') || str_contains($message, 'room') || str_contains($message, 'subject')) {
            $schedules = Schedule::query()
                ->where('user_id', $user->id)
                ->limit(5)
                ->get(['day', 'time_start', 'time_end', 'subject_code', 'subject_name', 'room']);

            if ($schedules->isNotEmpty()) {
                $lines = $schedules->map(
                    fn ($s) => "• {$s->day} {$s->time_start}–{$s->time_end}: {$s->subject_code} ({$s->room})"
                )->implode("\n");

                return "Here is your class schedule:\n{$lines}";
            }

            return 'View your class schedule in the Schedule tab of CampusConnect.';
        }

        if (str_contains($message, 'student') && (str_contains($message, 'how many') || str_contains($message, 'count') || str_contains($message, 'directory') || str_contains($message, 'list'))) {
            $count = Student::count();

            return "There are currently {$count} students registered in the CampusConnect directory. Open the Students tab to search, add, or edit records.";
        }

        $rules = [
            [['enroll', 'enrollment'], 'Enrollment information is available from the registrar. Prepare your student ID, clearance, and course prospectus before registering.'],
            [['scholarship', 'financial aid'], 'Contact the student services office for scholarship information.'],
            [['library', 'book'], 'Check the university library for current hours and borrowing rules.'],
            [['wifi', 'internet'], 'Contact the IT help desk for campus WiFi assistance.'],
            [['grade', 'gpa'], 'Check the student portal for your grades.'],
            [['study', 'exam', 'midterm'], 'Break your review into 45-minute focused blocks, summarize key concepts in your own words, and practice past problem sets.'],
            [['hello', 'hi', 'hey'], "Hello {$user->name}! Ask me about upcoming events, latest announcements, your class schedule, enrollment, scholarships, library, WiFi, or study tips."],
        ];

        foreach ($rules as [$keywords, $reply]) {
            foreach ($keywords as $keyword) {
                if (str_contains($message, $keyword)) {
                    return $reply;
                }
            }
        }

        return 'I can help with live campus events, announcements, your class schedule, enrollment, scholarships, library, WiFi, grades, or study tips. Try asking "What events are coming up?" or "Latest announcements".';
    }

    /** @return array<int, string> */
    private function suggestions(string $message): array
    {
        if (str_contains($message, 'enroll')) {
            return ['Enrollment requirements?', 'Where is the registrar?'];
        }

        if (str_contains($message, 'event')) {
            return ['How do I RSVP?', 'What events are coming up?'];
        }

        if (str_contains($message, 'study') || str_contains($message, 'exam')) {
            return ['Create a 3-day review schedule', 'How to avoid procrastination?'];
        }

        return ['What events are happening?', 'When is enrollment?', 'How do I connect to WiFi?'];
    }
}
