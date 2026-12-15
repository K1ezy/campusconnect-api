<?php

namespace Tests\Feature;

use App\Models\Announcement;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AnnouncementDeletionTest extends TestCase
{
    use RefreshDatabase;

    public function test_student_cannot_delete_announcements(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $student = User::factory()->create(['role' => 'student']);
        $announcement = Announcement::create([
            'user_id' => $admin->id,
            'title' => 'Campus Announcement',
            'body' => 'Important campus news.',
            'category' => 'General',
        ]);

        $this->actingAs($student)
            ->deleteJson("/api/v1/announcements/{$announcement->id}")
            ->assertStatus(403);

        $this->assertDatabaseHas('announcements', ['id' => $announcement->id]);
    }

    public function test_faculty_cannot_delete_announcements(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $faculty = User::factory()->create(['role' => 'faculty']);
        $announcement = Announcement::create([
            'user_id' => $admin->id,
            'title' => 'Campus Announcement',
            'body' => 'Important campus news.',
            'category' => 'General',
        ]);

        $this->actingAs($faculty)
            ->deleteJson("/api/v1/announcements/{$announcement->id}")
            ->assertStatus(403);

        $this->assertDatabaseHas('announcements', ['id' => $announcement->id]);
    }

    public function test_admin_can_delete_announcements(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $announcement = Announcement::create([
            'user_id' => $admin->id,
            'title' => 'Announcement to Delete',
            'body' => 'This announcement will be removed.',
            'category' => 'General',
        ]);

        $this->actingAs($admin)
            ->deleteJson("/api/v1/announcements/{$announcement->id}")
            ->assertOk()
            ->assertJson([
                'success' => true,
                'message' => '"Announcement to Delete" deleted.',
            ]);

        $this->assertDatabaseMissing('announcements', ['id' => $announcement->id]);
    }
}
