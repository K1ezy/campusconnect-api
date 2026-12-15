<?php

namespace Tests\Feature;

use App\Models\Announcement;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AnnouncementApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_health_check_returns_200_and_version(): void
    {
        $response = $this->getJson('/api/v1/health');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'CampusConnect API is running.',
                'version' => '1.0.0',
            ])
            ->assertJsonStructure([
                'success',
                'message',
                'version',
                'timestamp',
            ]);
    }

    public function test_unauthenticated_requests_are_blocked(): void
    {
        $response = $this->getJson('/api/v1/announcements');

        $response->assertStatus(401);
    }

    public function test_authenticated_user_can_list_active_announcements_with_eager_loaded_user(): void
    {
        $author = User::factory()->create(['name' => 'Admin User', 'role' => 'admin']);
        $student = User::factory()->create();

        Announcement::create([
            'user_id' => $author->id,
            'title' => 'Active Announcement',
            'body' => 'This is an active announcement.',
            'category' => 'Academic',
            'priority' => 'high',
            'is_pinned' => true,
            'expires_at' => now()->addDays(10),
        ]);

        Announcement::create([
            'user_id' => $author->id,
            'title' => 'Expired Announcement',
            'body' => 'This announcement has expired.',
            'category' => 'Academic',
            'priority' => 'low',
            'is_pinned' => false,
            'expires_at' => now()->subDay(),
        ]);

        $response = $this->actingAs($student)->getJson('/api/v1/announcements');

        $response->assertStatus(200)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.title', 'Active Announcement')
            ->assertJsonPath('data.0.user.name', 'Admin User')
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    '*' => [
                        'id', 'user_id', 'title', 'body', 'category',
                        'priority', 'is_pinned', 'created_at',
                        'user' => ['id', 'name', 'role'],
                    ],
                ],
            ]);
    }

    public function test_announcements_can_be_filtered_by_category_and_pinned(): void
    {
        $author = User::factory()->create();
        $student = User::factory()->create();

        Announcement::create([
            'user_id' => $author->id,
            'title' => 'Academic Pinned',
            'body' => 'Body',
            'category' => 'Academic',
            'is_pinned' => true,
        ]);

        Announcement::create([
            'user_id' => $author->id,
            'title' => 'Academic Unpinned',
            'body' => 'Body',
            'category' => 'Academic',
            'is_pinned' => false,
        ]);

        Announcement::create([
            'user_id' => $author->id,
            'title' => 'Events Item',
            'body' => 'Body',
            'category' => 'Events',
            'is_pinned' => true,
        ]);

        // Filter by category
        $responseCat = $this->actingAs($student)->getJson('/api/v1/announcements?category=Academic');
        $responseCat->assertStatus(200)->assertJsonCount(2, 'data');

        // Filter by pinned
        $responsePinned = $this->actingAs($student)->getJson('/api/v1/announcements?pinned=true');
        $responsePinned->assertStatus(200)->assertJsonCount(2, 'data');
    }

    public function test_authenticated_user_can_create_announcement(): void
    {
        $user = User::factory()->create(['role' => 'admin']);

        $payload = [
            'title' => 'Research Symposium 2025',
            'body' => 'Annual research paper presentations for all departments.',
            'category' => 'Academic',
            'priority' => 'medium',
            'is_pinned' => false,
        ];

        $response = $this->actingAs($user)->postJson('/api/v1/announcements', $payload);

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Announcement created successfully.',
                'data' => [
                    'title' => 'Research Symposium 2025',
                    'category' => 'Academic',
                    'user_id' => $user->id,
                ],
            ]);

        $this->assertDatabaseHas('announcements', [
            'title' => 'Research Symposium 2025',
            'user_id' => $user->id,
        ]);
    }

    public function test_show_announcement_returns_single_item_or_404(): void
    {
        $user = User::factory()->create();
        $ann = Announcement::create([
            'user_id' => $user->id,
            'title' => 'Specific Announcement',
            'body' => 'Content here',
            'category' => 'General',
        ]);

        $response = $this->actingAs($user)->getJson('/api/v1/announcements/'.$ann->id);
        $response->assertStatus(200)
            ->assertJsonPath('data.title', 'Specific Announcement');

        $missing = $this->actingAs($user)->getJson('/api/v1/announcements/99999');
        $missing->assertStatus(404)
            ->assertJson([
                'success' => false,
                'message' => 'Announcement not found.',
            ]);
    }

    public function test_update_announcement_persists_changes(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $ann = Announcement::create([
            'user_id' => $admin->id,
            'title' => 'Old Title',
            'body' => 'Old Body',
            'category' => 'General',
            'is_pinned' => false,
        ]);

        $response = $this->actingAs($admin)->putJson('/api/v1/announcements/'.$ann->id, [
            'title' => 'Updated Title',
            'is_pinned' => true,
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('data.title', 'Updated Title')
            ->assertJsonPath('data.is_pinned', true);

        $this->assertDatabaseHas('announcements', [
            'id' => $ann->id,
            'title' => 'Updated Title',
            'is_pinned' => 1,
        ]);
    }

    public function test_delete_announcement_removes_from_database(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $ann = Announcement::create([
            'user_id' => $admin->id,
            'title' => 'To Be Deleted',
            'body' => 'Body',
            'category' => 'General',
        ]);

        $response = $this->actingAs($admin)->deleteJson('/api/v1/announcements/'.$ann->id);

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => '"To Be Deleted" deleted.',
            ]);

        $this->assertDatabaseMissing('announcements', [
            'id' => $ann->id,
        ]);
    }
}
