<?php

namespace Tests\Feature;

use App\Models\Event;
use App\Models\EventRsvp;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class EventTest extends TestCase
{
    use RefreshDatabase;

    public function test_authenticated_user_can_list_events_with_organizer(): void
    {
        $organizer = User::factory()->create(['name' => 'Prof. Reyes', 'role' => 'faculty']);
        $student = User::factory()->create();

        Event::create([
            'user_id' => $organizer->id,
            'title' => 'IT Summit 2025: AI in the Real World',
            'description' => 'Keynote presentations and workshops.',
            'location' => 'IT Auditorium',
            'date' => '2025-09-22',
            'time_start' => '08:00:00',
            'time_end' => '17:00:00',
            'category' => 'Academic',
            'capacity' => 300,
        ]);

        $response = $this->actingAs($student)->getJson('/api/v1/events');

        $response->assertStatus(200)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.title', 'IT Summit 2025: AI in the Real World')
            ->assertJsonPath('data.0.organizer.name', 'Prof. Reyes');
    }

    public function test_rsvp_creates_record_in_event_rsvps_table(): void
    {
        $organizer = User::factory()->create();
        $student = User::factory()->create(['name' => 'Juan dela Cruz']);

        $event = Event::create([
            'user_id' => $organizer->id,
            'title' => 'University Foundation Week 2025',
            'description' => 'Celebration',
            'location' => 'Main Campus',
            'date' => '2025-08-18',
            'time_start' => '08:00:00',
            'time_end' => '22:00:00',
            'category' => 'University Event',
            'capacity' => 100,
        ]);

        $response = $this->actingAs($student)->postJson('/api/v1/events/'.$event->id.'/rsvp');

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'RSVP confirmed for "University Foundation Week 2025".',
                'data' => [
                    'event_title' => 'University Foundation Week 2025',
                    'user_name' => 'Juan dela Cruz',
                    'status' => 'confirmed',
                ],
            ]);

        $this->assertDatabaseHas('event_rsvps', [
            'user_id' => $student->id,
            'event_id' => $event->id,
            'status' => 'confirmed',
        ]);
    }

    public function test_rsvp_duplicate_is_blocked_with_409(): void
    {
        $organizer = User::factory()->create();
        $student = User::factory()->create();

        $event = Event::create([
            'user_id' => $organizer->id,
            'title' => 'Campus Job Fair 2025',
            'description' => 'Job Fair',
            'location' => 'Student Center',
            'date' => '2025-10-05',
            'time_start' => '09:00:00',
            'time_end' => '16:00:00',
            'category' => 'Career',
            'capacity' => 50,
        ]);

        EventRsvp::create([
            'user_id' => $student->id,
            'event_id' => $event->id,
            'status' => 'confirmed',
            'rsvp_at' => now(),
        ]);

        // Attempt duplicate RSVP
        $response = $this->actingAs($student)->postJson('/api/v1/events/'.$event->id.'/rsvp');

        $response->assertStatus(409)
            ->assertJson([
                'success' => false,
                'message' => 'Already RSVPed to this event.',
            ]);
    }

    public function test_events_index_includes_per_user_has_rsvped_flag(): void
    {
        $organizer = User::factory()->create(['role' => 'faculty']);
        $student = User::factory()->create(['role' => 'student']);

        $event = Event::create([
            'user_id' => $organizer->id,
            'title' => 'AI Workshop',
            'description' => 'Hands-on session',
            'location' => 'CITE Lab',
            'date' => now()->addDays(7)->toDateString(),
            'time_start' => '09:00:00',
            'time_end' => '11:00:00',
            'category' => 'Academic',
            'capacity' => 50,
        ]);

        $this->actingAs($student)->getJson('/api/v1/events')
            ->assertOk()
            ->assertJsonPath('data.0.has_rsvped', false);

        $this->actingAs($student)->postJson('/api/v1/events/'.$event->id.'/rsvp')
            ->assertCreated();

        $this->actingAs($student)->getJson('/api/v1/events')
            ->assertOk()
            ->assertJsonPath('data.0.has_rsvped', true);
    }

    public function test_rsvp_fails_when_capacity_is_full(): void
    {
        $organizer = User::factory()->create();
        $student1 = User::factory()->create();
        $student2 = User::factory()->create();

        $event = Event::create([
            'user_id' => $organizer->id,
            'title' => 'Small Workshop',
            'description' => 'Only 1 seat',
            'location' => 'Room 101',
            'date' => '2025-10-05',
            'time_start' => '09:00:00',
            'time_end' => '11:00:00',
            'category' => 'Academic',
            'capacity' => 1,
        ]);

        // Seat taken by student1
        EventRsvp::create([
            'user_id' => $student1->id,
            'event_id' => $event->id,
            'status' => 'confirmed',
            'rsvp_at' => now(),
        ]);

        // student2 tries to RSVP
        $response = $this->actingAs($student2)->postJson('/api/v1/events/'.$event->id.'/rsvp');

        $response->assertStatus(409)
            ->assertJson([
                'success' => false,
                'message' => 'Event is fully booked.',
            ]);
    }

    public function test_student_cannot_create_event(): void
    {
        $student = User::factory()->create(['role' => 'student']);

        $response = $this->actingAs($student)->postJson('/api/v1/events', [
            'title' => 'Student Event',
            'description' => 'Should be blocked',
            'location' => 'Hall',
            'date' => '2026-11-01',
            'time_start' => '10:00:00',
            'time_end' => '12:00:00',
            'category' => 'Social',
        ]);

        $response->assertStatus(403)
            ->assertJson([
                'success' => false,
                'message' => 'Faculty or administrator access required.',
            ]);
    }

    public function test_admin_can_rsvp_to_event(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $organizer = User::factory()->create(['role' => 'faculty']);
        $event = Event::create([
            'user_id' => $organizer->id,
            'title' => 'Faculty seminar',
            'description' => 'A seminar',
            'location' => 'Auditorium',
            'date' => '2026-11-01',
            'time_start' => '10:00:00',
            'time_end' => '12:00:00',
            'category' => 'Academic',
        ]);

        $this->actingAs($admin)->postJson('/api/v1/events/'.$event->id.'/rsvp')
            ->assertCreated();

        $this->assertDatabaseHas('event_rsvps', ['user_id' => $admin->id, 'event_id' => $event->id]);
    }

    public function test_faculty_can_create_event(): void
    {
        $faculty = User::factory()->create(['role' => 'faculty']);

        $response = $this->actingAs($faculty)->postJson('/api/v1/events', [
            'title' => 'Faculty Seminar',
            'description' => 'Academic seminar',
            'location' => 'Auditorium',
            'date' => now()->addDays(7)->toDateString(),
            'time_start' => '10:00:00',
            'time_end' => '12:00:00',
            'category' => 'Academic',
            'capacity' => 50,
        ]);

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Event created successfully.',
            ]);
    }

    public function test_admin_can_create_event(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);

        $response = $this->actingAs($admin)->postJson('/api/v1/events', [
            'title' => 'Admin Gala',
            'description' => 'University Gala',
            'location' => 'Main Ground',
            'date' => now()->addDays(7)->toDateString(),
            'time_start' => '10:00:00',
            'time_end' => '12:00:00',
            'category' => 'University Event',
            'capacity' => 50,
        ]);

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Event created successfully.',
            ]);
    }
}
