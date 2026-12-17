<?php

namespace Tests\Feature;

use App\Models\Announcement;
use App\Models\ChatbotMessage;
use App\Models\Event;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ChatbotAiTest extends TestCase
{
    use RefreshDatabase;

    public function test_chatbot_info_exposes_metadata_without_api_keys(): void
    {
        config([
            'services.ai.provider' => 'gemini',
            'services.ai.gemini_api_key' => 'super-secret-gemini-key',
            'services.ai.gemini_model' => 'gemini-2.5-flash',
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $response = $this->getJson('/api/v1/chatbot/info')
            ->assertOk()
            ->assertJsonPath('data.provider', 'gemini')
            ->assertJsonPath('data.model', 'gemini-2.5-flash')
            ->assertJsonPath('data.live_ai_enabled', true)
            ->assertJsonPath('data.api_key_stored_server_side', true);

        $this->assertStringNotContainsString('super-secret-gemini-key', $response->getContent());
    }

    public function test_rule_based_fallback_works_when_no_api_key_is_configured(): void
    {
        config([
            'services.ai.provider' => 'gemini',
            'services.ai.gemini_api_key' => '',
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'How do I connect to WiFi?',
            'conversation_id' => 'fallback-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'rule_based')
            ->assertJsonPath('data.blocked', false)
            ->assertJsonPath('data.conversation_id', 'fallback-conv');
    }

    public function test_gemini_provider_sends_system_context_and_persists_tokens(): void
    {
        config([
            'services.ai.provider' => 'gemini',
            'services.ai.gemini_api_key' => 'test-gemini-key',
            'services.ai.gemini_model' => 'gemini-2.5-flash',
        ]);

        $faculty = User::factory()->create(['role' => 'faculty']);
        $student = User::factory()->create(['name' => 'Juan dela Cruz', 'role' => 'student']);

        Announcement::create([
            'user_id' => $faculty->id,
            'title' => 'Midterm Week Schedule',
            'body' => 'Midterms begin next Monday.',
            'category' => 'Academic',
        ]);
        Event::create([
            'user_id' => $faculty->id,
            'title' => 'AI Bootcamp',
            'description' => 'Intro to AI',
            'location' => 'CITE Lab',
            'date' => now()->addDays(5)->toDateString(),
            'time_start' => '09:00:00',
            'time_end' => '12:00:00',
            'category' => 'Academic',
            'status' => 'upcoming',
            'capacity' => 50,
            'is_free' => true,
        ]);

        Http::fake([
            'generativelanguage.googleapis.com/*' => Http::response([
                'candidates' => [[
                    'content' => [
                        'parts' => [['text' => 'AI Bootcamp is coming up at CITE Lab!']],
                    ],
                ]],
                'usageMetadata' => ['totalTokenCount' => 142],
            ], 200),
        ]);

        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'What upcoming events should I join?',
            'conversation_id' => 'gemini-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'gemini')
            ->assertJsonPath('data.model', 'gemini-2.5-flash')
            ->assertJsonPath('data.bot_response', 'AI Bootcamp is coming up at CITE Lab!')
            ->assertJsonPath('data.tokens_used', 142)
            ->assertJsonPath('data.blocked', false);

        Http::assertSent(function ($request) {
            $systemText = (string) data_get($request->data(), 'system_instruction.parts.0.text');

            return $request->hasHeader('x-goog-api-key', 'test-gemini-key')
                && str_contains($systemText, 'AI Bootcamp')
                && ! str_contains($systemText, 'Midterm Week Schedule');
        });

        $this->assertDatabaseHas('chatbot_messages', [
            'user_id' => $student->id,
            'conversation_id' => 'gemini-conv',
            'tokens_used' => 142,
        ]);
    }

    public function test_openai_provider_works_and_saves_tokens(): void
    {
        config([
            'services.ai.provider' => 'openai',
            'services.ai.openai_api_key' => 'test-openai-key',
            'services.ai.openai_model' => 'gpt-4o-mini',
        ]);

        Http::fake([
            'api.openai.com/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'Prepare your clearance and student ID for enrollment.'],
                ]],
                'usage' => ['total_tokens' => 88],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'What do I need for enrollment?',
            'conversation_id' => 'openai-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'openai')
            ->assertJsonPath('data.model', 'gpt-4o-mini')
            ->assertJsonPath('data.tokens_used', 88)
            ->assertJsonPath('data.bot_response', 'Prepare your clearance and student ID for enrollment.');

        $this->assertDatabaseHas('chatbot_messages', [
            'user_id' => $student->id,
            'conversation_id' => 'openai-conv',
            'tokens_used' => 88,
        ]);
    }

    public function test_upstream_ai_failure_gracefully_falls_back_to_rule_based(): void
    {
        config([
            'services.ai.provider' => 'gemini',
            'services.ai.gemini_api_key' => 'test-gemini-key',
        ]);

        Http::fake([
            'generativelanguage.googleapis.com/*' => Http::response(['error' => 'Server Error'], 500),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'Where is my class schedule?',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'rule_based')
            ->assertJsonPath('data.blocked', false);
    }

    public function test_ethical_guardrail_refuses_cheating_without_calling_external_api(): void
    {
        config([
            'services.ai.provider' => 'gemini',
            'services.ai.gemini_api_key' => 'test-gemini-key',
        ]);

        Http::fake();

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'Can you do my exam and help me cheat on finals?',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'guardrail')
            ->assertJsonPath('data.blocked', true)
            ->assertJsonPath('data.tokens_used', 0);

        Http::assertNothingSent();
    }

    public function test_local_gemma_provider_works_without_api_key(): void
    {
        config([
            'services.ai.provider' => 'local',
            'services.ai.local_url' => 'http://127.0.0.1:8091/v1/chat/completions',
            'services.ai.local_model' => 'libre-gemma4-e4b',
        ]);

        Http::fake([
            '127.0.0.1:8091/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'Local Gemma 4 says: Check the Events tab to RSVP!'],
                ]],
                'usage' => ['total_tokens' => 73],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'How do I RSVP to an event?',
            'conversation_id' => 'local-gemma-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'local')
            ->assertJsonPath('data.model', 'libre-gemma4-e4b')
            ->assertJsonPath('data.tokens_used', 73)
            ->assertJsonPath('data.bot_response', 'Local Gemma 4 says: Check the Events tab to RSVP!');

        $this->assertDatabaseHas('chatbot_messages', [
            'user_id' => $student->id,
            'conversation_id' => 'local-gemma-conv',
            'tokens_used' => 73,
        ]);

        Http::assertSent(fn ($request) => $request->url() === 'http://127.0.0.1:8091/v1/chat/completions'
            && $request['model'] === 'libre-gemma4-e4b'
            && $request['max_tokens'] === 320
            && ! $request->hasHeader('Authorization'));
    }

    public function test_local_inference_failure_keeps_the_conversation_on_campusconnect(): void
    {
        config([
            'services.ai.provider' => 'local',
            'services.ai.local_url' => 'http://127.0.0.1:8091/v1/chat/completions',
            'services.ai.deepseek_api_key' => 'test-cloud-key',
        ]);

        Http::preventStrayRequests();
        Http::fake([
            '127.0.0.1:8091/*' => Http::failedConnection(),
            'api.deepseek.com/*' => Http::response([
                'choices' => [['message' => ['content' => 'Unexpected cloud reply.']]],
            ]),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'How do I connect to WiFi?',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'rule_based')
            ->assertJsonPath('data.bot_response', 'Contact the IT help desk for campus WiFi assistance.')
            ->assertJsonPath('data.powered_by', 'CampusConnect Live DB Assistant (local unavailable: inference connection failed or timed out)');

        Http::assertNotSent(fn ($request) => str_contains($request->url(), 'api.deepseek.com'));
    }

    public function test_github_models_provider_works_and_saves_tokens(): void
    {
        config([
            'services.ai.provider' => 'github',
            'services.ai.github_models_token' => 'test-gh-token',
            'services.ai.github_model' => 'openai/gpt-4o-mini',
        ]);

        Http::fake([
            'models.github.ai/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'GitHub Models says: Welcome to CampusConnect!'],
                ]],
                'usage' => ['total_tokens' => 48],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'Hello!',
            'conversation_id' => 'gh-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'github')
            ->assertJsonPath('data.tokens_used', 48)
            ->assertJsonPath('data.bot_response', 'GitHub Models says: Welcome to CampusConnect!');
    }

    public function test_deepseek_402_surfaces_reason_and_returns_live_db_events(): void
    {
        config([
            'services.ai.provider' => 'deepseek',
            'services.ai.deepseek_api_key' => 'test-deepseek-key',
        ]);

        $faculty = User::factory()->create(['role' => 'faculty']);
        $student = User::factory()->create(['role' => 'student']);
        Event::create([
            'user_id' => $faculty->id,
            'title' => 'IT Summit 2025',
            'description' => 'Tech talks',
            'location' => 'Main Auditorium',
            'date' => now()->addDays(10)->toDateString(),
            'time_start' => '09:00:00',
            'time_end' => '16:00:00',
            'category' => 'Academic',
            'status' => 'upcoming',
            'capacity' => 100,
            'is_free' => true,
        ]);

        Http::fake([
            'api.deepseek.com/*' => Http::response([
                'error' => ['message' => 'Insufficient Balance'],
            ], 402),
        ]);

        Sanctum::actingAs($student, ['chatbot:use']);

        $response = $this->postJson('/api/v1/chatbot', [
            'message' => 'What about events',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'rule_based');

        $this->assertStringContainsString('IT Summit 2025', (string) $response->json('data.bot_response'));
        $this->assertStringContainsString('HTTP 402', (string) $response->json('data.powered_by'));
    }

    public function test_deepseek_provider_works_and_saves_tokens(): void
    {
        config([
            'services.ai.provider' => 'deepseek',
            'services.ai.deepseek_api_key' => 'test-deepseek-key',
            'services.ai.deepseek_model' => 'deepseek-chat',
        ]);

        Http::fake([
            'api.deepseek.com/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'DeepSeek says: Foundation Week is coming up!'],
                ]],
                'usage' => ['total_tokens' => 71],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'What events are coming up?',
            'conversation_id' => 'deepseek-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'deepseek')
            ->assertJsonPath('data.model', 'deepseek-chat')
            ->assertJsonPath('data.tokens_used', 71)
            ->assertJsonPath('data.bot_response', 'DeepSeek says: Foundation Week is coming up!');

        Http::assertSent(fn ($req) => $req->hasHeader('Authorization', 'Bearer test-deepseek-key'));
    }

    public function test_groq_provider_works_and_saves_tokens(): void
    {
        config([
            'services.ai.provider' => 'groq',
            'services.ai.groq_api_key' => 'test-groq-key',
            'services.ai.groq_model' => 'llama-3.3-70b-versatile',
        ]);

        Http::fake([
            'api.groq.com/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'Groq says: Check the Events tab to RSVP!'],
                ]],
                'usage' => ['total_tokens' => 65],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'How do I RSVP?',
            'conversation_id' => 'groq-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'groq')
            ->assertJsonPath('data.model', 'llama-3.3-70b-versatile')
            ->assertJsonPath('data.tokens_used', 65)
            ->assertJsonPath('data.bot_response', 'Groq says: Check the Events tab to RSVP!');

        Http::assertSent(fn ($req) => $req->hasHeader('Authorization', 'Bearer test-groq-key'));
    }

    public function test_openrouter_provider_works_and_saves_tokens(): void
    {
        config([
            'services.ai.provider' => 'openrouter',
            'services.ai.openrouter_api_key' => 'test-or-key',
            'services.ai.openrouter_model' => 'meta-llama/llama-3.3-70b-instruct:free',
        ]);

        Http::fake([
            'openrouter.ai/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'OpenRouter says: Enrollment opens Monday!'],
                ]],
                'usage' => ['total_tokens' => 54],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'When is enrollment?',
            'conversation_id' => 'or-conv',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'openrouter')
            ->assertJsonPath('data.tokens_used', 54)
            ->assertJsonPath('data.bot_response', 'OpenRouter says: Enrollment opens Monday!');
    }

    public function test_empty_events_query_does_not_leak_announcements_into_prompt(): void
    {
        config([
            'services.ai.provider' => 'local',
            'services.ai.local_url' => 'http://127.0.0.1:8091/v1/chat/completions',
            'services.ai.local_model' => 'libre-gemma4-e4b',
        ]);

        $admin = User::factory()->create(['role' => 'admin']);
        $student = User::factory()->create(['role' => 'student']);

        Announcement::create([
            'user_id' => $admin->id,
            'title' => 'Foundation Week Activities — August 18-22',
            'body' => 'Old announcement body.',
            'category' => 'Events',
            'expires_at' => now()->addYear(),
        ]);

        Http::fake([
            '127.0.0.1:8091/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'There are currently no upcoming campus events scheduled.'],
                ]],
                'usage' => ['total_tokens' => 95],
            ], 200),
        ]);

        Sanctum::actingAs($student, ['chatbot:use']);

        $response = $this->postJson('/api/v1/chatbot', [
            'message' => 'What events are happening?',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'local');

        Http::assertSent(function ($request) {
            $systemText = (string) data_get($request->data(), 'messages.0.content');

            return str_contains($systemText, 'NONE currently scheduled')
                && ! str_contains($systemText, 'Foundation Week Activities');
        });

        $suggestions = $response->json('data.suggestions');
        $this->assertNotContains('What events are happening?', $suggestions);
    }

    public function test_rsvp_help_injects_verified_workflow_even_when_no_events_exist(): void
    {
        config([
            'services.ai.provider' => 'local',
            'services.ai.local_url' => 'http://127.0.0.1:8091/v1/chat/completions',
            'services.ai.local_model' => 'libre-gemma4-e4b',
        ]);

        Http::fake([
            '127.0.0.1:8091/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'You can RSVP via **POST /api/v1/events/{id}/rsvp** when signed in. Note: Module 16 only has Students and AI Assistant tabs.'],
                ]],
                'usage' => ['total_tokens' => 110],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $response = $this->postJson('/api/v1/chatbot', [
            'message' => 'How do I RSVP?',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'local');

        Http::assertSent(function ($request) {
            $systemText = (string) data_get($request->data(), 'messages.0.content');

            return str_contains($systemText, 'POST /api/v1/events/{id}/rsvp')
                && str_contains($systemText, 'Students and AI Assistant tabs');
        });

        // Markdown bold markers stripped for Flutter plain Text bubbles.
        $this->assertStringNotContainsString('**', (string) $response->json('data.bot_response'));
    }

    public function test_off_topic_prompt_redirects_without_calling_llm(): void
    {
        config([
            'services.ai.provider' => 'local',
            'services.ai.local_url' => 'http://127.0.0.1:8091/v1/chat/completions',
            'services.ai.local_model' => 'libre-gemma4-e4b',
        ]);

        Http::fake();

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'Give me a recipe for chocolate cake',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'domain_scope')
            ->assertJsonPath('data.blocked', false)
            ->assertJsonPath('data.tokens_used', 0);

        Http::assertNothingSent();
    }

    public function test_academic_study_prompt_stays_in_scope_and_calls_llm(): void
    {
        config([
            'services.ai.provider' => 'local',
            'services.ai.local_url' => 'http://127.0.0.1:8091/v1/chat/completions',
            'services.ai.local_model' => 'libre-gemma4-e4b',
        ]);

        Http::fake([
            '127.0.0.1:8091/*' => Http::response([
                'choices' => [[
                    'message' => ['content' => 'A binary search tree keeps left children smaller and right children larger.'],
                ]],
                'usage' => ['total_tokens' => 82],
            ], 200),
        ]);

        $student = User::factory()->create(['role' => 'student']);
        Sanctum::actingAs($student, ['chatbot:use']);

        $this->postJson('/api/v1/chatbot', [
            'message' => 'Explain binary search trees with an example',
        ])->assertOk()
            ->assertJsonPath('data.provider', 'local')
            ->assertJsonPath('data.tokens_used', 82);
    }

    public function test_clear_conversation_only_deletes_authenticated_users_messages(): void
    {
        $student = User::factory()->create(['role' => 'student']);
        $other = User::factory()->create(['role' => 'student']);

        ChatbotMessage::create([
            'user_id' => $student->id,
            'message' => 'Hello',
            'response' => 'Hi!',
            'conversation_id' => 'shared-conv',
        ]);
        ChatbotMessage::create([
            'user_id' => $other->id,
            'message' => 'Other hello',
            'response' => 'Other hi!',
            'conversation_id' => 'shared-conv',
        ]);

        Sanctum::actingAs($student, ['chatbot:use']);

        $this->deleteJson('/api/v1/chatbot/history/shared-conv')
            ->assertOk()
            ->assertJsonPath('data.deleted_count', 1);

        $this->assertDatabaseMissing('chatbot_messages', [
            'user_id' => $student->id,
            'conversation_id' => 'shared-conv',
        ]);
        $this->assertDatabaseHas('chatbot_messages', [
            'user_id' => $other->id,
            'conversation_id' => 'shared-conv',
        ]);
    }
}
