<?php

namespace Tests\Feature;

use App\Models\Student;
use App\Models\User;
use Database\Seeders\StudentSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class StudentApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_students_endpoint_requires_authentication(): void
    {
        $this->getJson('/api/students')->assertStatus(401);
    }

    public function test_authenticated_user_can_list_paginated_and_filtered_students(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => 'student']));
        $this->seed(StudentSeeder::class);

        $this->getJson('/api/students?page=1&per_page=10')
            ->assertOk()
            ->assertJsonCount(10, 'data')
            ->assertJsonPath('meta.total', 12)
            ->assertJsonPath('meta.last_page', 2);

        $this->getJson('/api/students?search=juan')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.email', 'juan@nemsu.edu.ph');
    }

    public function test_authenticated_user_can_crud_student_and_validation_enforces_uniqueness(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => 'student']));

        $create = $this->postJson('/api/students', [
            'name' => 'Elena Cruz',
            'email' => 'elena@nemsu.edu.ph',
            'course' => 'BSCS',
            'year_level' => 2,
            'student_number' => '2025-9001',
        ]);

        $create->assertCreated()
            ->assertJsonPath('data.name', 'Elena Cruz')
            ->assertJsonPath('data.year_level', 2);

        $id = $create->json('data.id');

        // Duplicate email rejected with custom message
        $this->postJson('/api/students', [
            'name' => 'Duplicate',
            'email' => 'elena@nemsu.edu.ph',
            'course' => 'BSIT',
            'year_level' => 1,
        ])->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'This email is already registered.');

        // Show single student
        $this->getJson("/api/students/{$id}")
            ->assertOk()
            ->assertJsonPath('email', 'elena@nemsu.edu.ph');

        // Update keeping own email & student_number succeeds
        $this->putJson("/api/students/{$id}", [
            'name' => 'Elena M. Cruz',
            'email' => 'elena@nemsu.edu.ph',
            'course' => 'BSCS',
            'year_level' => 3,
            'student_number' => '2025-9001',
        ])->assertOk()
            ->assertJsonPath('data.name', 'Elena M. Cruz')
            ->assertJsonPath('data.year_level', 3);

        // Delete student
        $this->deleteJson("/api/students/{$id}")->assertNoContent();
        $this->assertDatabaseMissing('students', ['id' => $id]);
    }

    public function test_student_seeder_is_idempotent(): void
    {
        $this->seed(StudentSeeder::class);
        $this->seed(StudentSeeder::class);

        $this->assertSame(12, Student::count());
    }
}
