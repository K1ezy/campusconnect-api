<?php

namespace Tests\Feature;

use App\Models\ChatbotMessage;
use App\Models\Event;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class Module12ApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_event_creation_validates_capacity_and_time_order(): void
    {
        $faculty = User::factory()->create(['role' => 'faculty']);

        $this->actingAs($faculty)->postJson('/api/v1/events', [
            'title' => 'New workshop',
            'description' => 'Workshop',
            'location' => 'Hall',
            'date' => now()->addWeek()->toDateString(),
            'time_start' => '12:00:00',
            'time_end' => '10:00:00',
            'category' => 'Academic',
        ])->assertUnprocessable()->assertJsonValidationErrors(['capacity', 'time_end']);

        $this->assertDatabaseMissing('events', ['title' => 'New workshop']);
    }

    public function test_event_list_filters_status_and_free_and_includes_counts(): void
    {
        $faculty = User::factory()->create(['role' => 'faculty']);
        $student = User::factory()->create(['role' => 'student']);
        $event = Event::create([
            'user_id' => $faculty->id,
            'title' => 'Free workshop',
            'description' => 'Workshop',
            'location' => 'Hall',
            'date' => now()->addWeek()->toDateString(),
            'time_start' => '10:00:00',
            'time_end' => '11:00:00',
            'category' => 'Academic',
            'status' => 'upcoming',
            'capacity' => 2,
            'is_free' => true,
        ]);
        Event::create([
            'user_id' => $faculty->id,
            'title' => 'Paid workshop',
            'description' => 'Workshop',
            'location' => 'Hall',
            'date' => now()->addWeek()->toDateString(),
            'time_start' => '10:00:00',
            'time_end' => '11:00:00',
            'category' => 'Academic',
            'status' => 'upcoming',
            'capacity' => 2,
            'is_free' => false,
        ]);

        $this->actingAs($student)->getJson('/api/v1/events?status=upcoming&free=1')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $event->id)
            ->assertJsonPath('data.0.rsvp_count', 0)
            ->assertJsonPath('data.0.seats_available', 2)
            ->assertJsonPath('data.0.is_full', false);
    }

    public function test_rsvp_rejects_passed_registration_deadline(): void
    {
        $faculty = User::factory()->create(['role' => 'faculty']);
        $student = User::factory()->create(['role' => 'student']);
        $event = Event::create([
            'user_id' => $faculty->id,
            'title' => 'Closed workshop',
            'description' => 'Workshop',
            'location' => 'Hall',
            'date' => now()->addWeek()->toDateString(),
            'time_start' => '10:00:00',
            'time_end' => '11:00:00',
            'category' => 'Academic',
            'capacity' => 2,
            'registration_deadline' => now()->subDay()->toDateString(),
        ]);

        $this->actingAs($student)->postJson('/api/v1/events/'.$event->id.'/rsvp')
            ->assertUnprocessable()
            ->assertJsonPath('message', 'Registration deadline has passed.');

        $this->assertDatabaseMissing('event_rsvps', ['event_id' => $event->id, 'user_id' => $student->id]);
    }

    public function test_chatbot_persists_response_and_history_is_user_scoped(): void
    {
        $student = User::factory()->create(['role' => 'student']);
        $other = User::factory()->create(['role' => 'student']);
        ChatbotMessage::create([
            'user_id' => $other->id,
            'message' => 'Private question',
            'response' => 'Private answer',
            'conversation_id' => 'private',
        ]);

        $this->actingAs($student)->postJson('/api/v1/chatbot', [
            'message' => 'What events are coming?',
            'conversation_id' => 'test-conversation',
        ])->assertOk()
            ->assertJsonPath('data.conversation_id', 'test-conversation')
            ->assertJsonPath('data.user_message', 'What events are coming?');

        $this->assertDatabaseHas('chatbot_messages', [
            'user_id' => $student->id,
            'conversation_id' => 'test-conversation',
        ]);

        $this->actingAs($student)->getJson('/api/v1/chatbot/history')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.message', 'What events are coming?');
    }
}
