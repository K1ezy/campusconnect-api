<?php

namespace Tests\Feature;

use App\Models\Schedule;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ScheduleTest extends TestCase
{
    use RefreshDatabase;

    public function test_non_student_cannot_view_schedule(): void
    {
        foreach (['faculty', 'admin'] as $role) {
            $user = User::factory()->create(['role' => $role]);
            $token = $user->createToken('test-schedule')->plainTextToken;

            $this->app['auth']->forgetGuards();
            $this->withHeader('Authorization', 'Bearer '.$token)->getJson('/api/v1/schedules')
                ->assertForbidden()
                ->assertJsonPath('message', 'Student access required.');
        }
    }

    public function test_authenticated_student_can_retrieve_weekly_schedule_grouped_by_day(): void
    {
        $student = User::factory()->create(['name' => 'Juan dela Cruz', 'student_id' => '2021-00123', 'role' => 'student']);

        Schedule::create([
            'user_id' => $student->id,
            'subject_code' => 'IT321',
            'subject_name' => 'Mobile Computing',
            'instructor' => 'Prof. Maria Santos',
            'room' => 'IT Lab 3',
            'day' => 'Monday',
            'time_start' => '07:30:00',
            'time_end' => '09:00:00',
            'units' => 3,
            'semester' => '1st',
            'school_year' => '2025-2026',
        ]);

        Schedule::create([
            'user_id' => $student->id,
            'subject_code' => 'IT322',
            'subject_name' => 'Web Systems',
            'instructor' => 'Prof. Jose Reyes',
            'room' => 'IT Lab 1',
            'day' => 'Monday',
            'time_start' => '09:00:00',
            'time_end' => '10:30:00',
            'units' => 3,
            'semester' => '1st',
            'school_year' => '2025-2026',
        ]);

        $response = $this->actingAs($student)->getJson('/api/v1/schedules');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Schedule retrieved.',
            ])
            ->assertJsonPath('data.student.name', 'Juan dela Cruz')
            ->assertJsonPath('data.summary.total_subjects', 2)
            ->assertJsonPath('data.summary.total_units', 6)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'student' => ['id', 'name', 'student_id'],
                    'weekly_schedule' => [
                        '*' => ['day', 'classes'],
                    ],
                    'summary' => ['total_subjects', 'total_units'],
                ],
            ]);
    }

    public function test_filter_schedule_by_specific_day(): void
    {
        $student = User::factory()->create(['role' => 'student']);

        Schedule::create([
            'user_id' => $student->id,
            'subject_code' => 'IT321',
            'subject_name' => 'Mobile Computing',
            'instructor' => 'Prof. Maria Santos',
            'room' => 'IT Lab 3',
            'day' => 'Monday',
            'time_start' => '07:30:00',
            'time_end' => '09:00:00',
            'units' => 3,
            'semester' => '1st',
            'school_year' => '2025-2026',
        ]);

        Schedule::create([
            'user_id' => $student->id,
            'subject_code' => 'IT323',
            'subject_name' => 'Information Assurance',
            'instructor' => 'Prof. Carlos Mendoza',
            'room' => 'Room 305',
            'day' => 'Tuesday',
            'time_start' => '10:30:00',
            'time_end' => '12:00:00',
            'units' => 3,
            'semester' => '1st',
            'school_year' => '2025-2026',
        ]);

        $response = $this->actingAs($student)->getJson('/api/v1/schedules?day=Monday');

        $response->assertStatus(200);
        $weekly = $response->json('data.weekly_schedule');
        $mondaySlot = collect($weekly)->firstWhere('day', 'Monday');
        $tuesdaySlot = collect($weekly)->firstWhere('day', 'Tuesday');

        $this->assertCount(1, $mondaySlot['classes']);
        $this->assertCount(0, $tuesdaySlot['classes']);
    }
}
