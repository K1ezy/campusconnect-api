<?php

namespace App\Services;

use App\Models\Announcement;
use App\Models\Event;
use App\Models\Schedule;
use App\Models\Student;
use App\Models\User;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class AiChatService
{
    public const DISCLAIMER = 'AI responses may be inaccurate. Verify official deadlines, grades, and policies with NEMSU offices.';

    private ?string $lastUpstreamError = null;

    private CampusRagService $rag;

    public function __construct(?CampusRagService $rag = null)
    {
        $this->rag = $rag ?? new CampusRagService;
    }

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

        $rag = $this->rag->retrieve($user, $message);
        $normalized = strtolower(trim($message));

        if ($rag['scope'] === 'off_topic') {
            return [
                'reply' => (string) config('campus_knowledge.off_topic_redirect'),
                'provider' => 'domain_scope',
                'model' => null,
                'powered_by' => 'CampusConnect Domain Scope',
                'tokens_used' => 0,
                'blocked' => false,
                'suggestions' => $this->rag->suggestionsFor([], $normalized),
                'ai_disclaimer' => self::DISCLAIMER,
            ];
        }

        $provider = $this->configuredProvider();
        $order = match ($provider) {
            'local' => $this->hasLocalUrl() ? ['local'] : [],
            'rule_based' => [],
            default => array_unique([$provider, 'github', 'openrouter', 'groq', 'deepseek', 'gemini', 'openai']),
        };

        // For strictly factual live-DB queries, omit prior turns so stale claims cannot override live records.
        $effectiveHistory = $rag['strict_live_db'] ? [] : array_slice($history, -3);
        $systemPrompt = null;

        foreach ($order as $candidate) {
            if ($candidate !== 'local' && ! $this->hasKey($candidate)) {
                continue;
            }

            $systemPrompt ??= $this->rag->buildSystemPrompt($user, $rag);
            $result = match ($candidate) {
                'local' => $this->callLocalGemma($systemPrompt, $message, $effectiveHistory),
                'github' => $this->callGitHubModels($systemPrompt, $message, $effectiveHistory),
                'deepseek' => $this->callDeepSeek($systemPrompt, $message, $effectiveHistory),
                'groq' => $this->callGroq($systemPrompt, $message, $effectiveHistory),
                'openrouter' => $this->callOpenRouter($systemPrompt, $message, $effectiveHistory),
                'gemini' => $this->callGemini($systemPrompt, $message, $effectiveHistory),
                'openai' => $this->callOpenAi($systemPrompt, $message, $effectiveHistory),
            };
            if ($result !== null) {
                $result['reply'] = $this->rag->sanitizeOutput((string) $result['reply']);
                $result['suggestions'] = $this->rag->suggestionsFor($rag['intents'], $normalized);

                return $result;
            }
        }

        $poweredBy = $this->lastUpstreamError !== null
            ? "CampusConnect Live DB Assistant ({$provider} unavailable: {$this->lastUpstreamError})"
            : 'CampusConnect Live DB Assistant';

        return [
            'reply' => $this->ruleBasedResponse($user, $normalized, $rag),
            'provider' => 'rule_based',
            'model' => null,
            'powered_by' => $poweredBy,
            'tokens_used' => null,
            'blocked' => false,
            'suggestions' => $this->rag->suggestionsFor($rag['intents'], $normalized),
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
            'local' => (string) config('services.ai.local_model'),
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
            ->active()
            ->latest()
            ->limit(5)
            ->get(['title', 'category']);

        $events = Event::query()
            ->upcoming()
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
            '5. Help students study by explaining academic concepts and suggesting practice. Refuse to complete graded work for them.',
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
        $url = trim((string) config('services.ai.local_url'));
        $model = (string) config('services.ai.local_model');
        $recentHistory = array_slice($history, -4);
        foreach ($recentHistory as $index => $turn) {
            $recentHistory[$index]['response'] = mb_substr($turn['response'], 0, 1200);
        }

        return $this->callOpenAiCompatible(
            url: $url,
            model: $model,
            provider: 'local',
            poweredBy: "Local Gemma 4 ({$model})",
            systemPrompt: $systemPrompt,
            message: $message,
            history: $recentHistory,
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
        $local = $provider === 'local';
        $timeout = $local
            ? max(1, (int) config('services.ai.local_timeout', 25))
            : (int) config('services.ai.timeout', 60);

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
            if ($local) {
                $client = $client->connectTimeout(2)->withoutRedirecting();
            }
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
                'max_tokens' => $local ? 320 : 512,
            ]);

            if (! $response->successful()) {
                $errDetail = $local ? null : data_get($response->json(), 'error.message', data_get($response->json(), 'message'));
                $shortErr = is_string($errDetail) && trim($errDetail) !== '' ? ': '.mb_substr(trim($errDetail), 0, 80) : '';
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
                if ($local) {
                    $this->lastUpstreamError = 'empty model response';
                }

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
            if ($local) {
                $this->lastUpstreamError = $e instanceof ConnectionException
                    ? 'inference connection failed or timed out'
                    : 'inference request failed';
            }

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

    /**
     * @param  array{scope: string, intents: array<int, string>, sections: array<int, array{title: string, body: string}>, db_facts: array<string, mixed>}  $rag
     */
    private function ruleBasedResponse(User $user, string $message, array $rag): string
    {
        $intents = $rag['intents'];

        if (in_array('rsvp', $intents, true)) {
            $rsvpGuide = (string) config('campus_knowledge.rsvp_help');
            $events = $rag['db_facts']['upcoming_events'] ?? collect();
            if ($events->isNotEmpty()) {
                $lines = $events->map(
                    fn ($e) => "• {$e->title} — {$e->date?->toDateString()} at {$e->location}"
                )->implode("\n");

                return "{$rsvpGuide}\n\nUpcoming events currently open:\n{$lines}";
            }

            return "{$rsvpGuide}\n\nThere are no upcoming events scheduled right now.";
        }

        if (in_array('events', $intents, true)) {
            $events = $rag['db_facts']['upcoming_events'] ?? Event::query()
                ->upcoming()
                ->orderBy('date')
                ->limit(5)
                ->get(['title', 'date', 'location']);

            if ($events->isNotEmpty()) {
                $lines = $events->map(
                    fn ($e) => "• {$e->title} — {$e->date?->toDateString()} at {$e->location}"
                )->implode("\n");

                return "Here are the upcoming campus events:\n{$lines}\n\nNote: RSVP is supported via the backend API (POST /api/v1/events/{id}/rsvp) and the full Module 14 client.";
            }

            return 'There are no upcoming events scheduled in CampusConnect right now.';
        }

        if (in_array('announcements', $intents, true)) {
            $announcements = $rag['db_facts']['announcements'] ?? Announcement::query()
                ->active()
                ->latest()
                ->limit(5)
                ->get(['title', 'category']);

            if ($announcements->isNotEmpty()) {
                $lines = $announcements->map(
                    fn ($a) => "• [{$a->category}] {$a->title}"
                )->implode("\n");

                return "Latest campus announcements:\n{$lines}";
            }

            return 'There are no active campus announcements right now.';
        }

        if (in_array('schedules', $intents, true)) {
            $schedules = $rag['db_facts']['schedules'] ?? Schedule::query()
                ->where('user_id', $user->id)
                ->limit(5)
                ->get(['day', 'time_start', 'time_end', 'subject_code', 'subject_name', 'room']);

            if ($schedules->isNotEmpty()) {
                $lines = $schedules->map(
                    fn ($s) => "• {$s->day} {$s->time_start}–{$s->time_end}: {$s->subject_code} ({$s->room})"
                )->implode("\n");

                return "Here is your class schedule:\n{$lines}";
            }

            return 'No class schedule records were found for your account.';
        }

        if (in_array('students', $intents, true)) {
            $count = $rag['db_facts']['student_count'] ?? Student::count();

            return "There are currently {$count} students registered in the CampusConnect directory. Open the Students tab to search, add, or edit records.";
        }

        $rules = [
            [['enroll', 'enrollment'], 'Enrollment information is available from the registrar. Prepare your student ID, clearance, and course prospectus before registering.'],
            [['scholarship', 'financial aid'], 'Contact the Office of Student Services (OSS) for scholarship information.'],
            [['library', 'book'], 'Check the university library for current hours and borrowing rules.'],
            [['wifi', 'internet'], 'Contact the IT help desk for campus WiFi assistance.'],
            [['grade', 'gpa'], 'Check the official NEMSU student portal for your grades.'],
            [['study', 'exam', 'midterm'], 'Break your review into 45-minute focused blocks, summarize key concepts in your own words, and practice past problem sets.'],
            [['hello', 'hi', 'hey', 'good morning', 'goodmorning'], "Hello {$user->name}! Ask me about upcoming events, latest announcements, RSVP rules, your class schedule, enrollment, scholarships, library, WiFi, or study tips."],
        ];

        foreach ($rules as [$keywords, $reply]) {
            foreach ($keywords as $keyword) {
                if (str_contains($message, $keyword)) {
                    return $reply;
                }
            }
        }

        return 'I can help with live campus events, announcements, RSVP instructions, your class schedule, enrollment, scholarships, library, WiFi, grades, or study tips. Try asking "What events are coming up?" or "How do I RSVP?".';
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
