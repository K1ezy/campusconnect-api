<?php

namespace Tests\Feature;

use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class NotificationTest extends TestCase
{
    use RefreshDatabase;

    public function test_authenticated_user_can_list_notifications_with_unread_count(): void
    {
        $user = User::factory()->create();

        Notification::create([
            'user_id' => $user->id,
            'title' => 'Enrollment Reminder',
            'message' => 'Complete enrollment immediately.',
            'type' => 'warning',
            'is_read' => false,
        ]);

        Notification::create([
            'user_id' => $user->id,
            'title' => 'Grade Released',
            'message' => 'Midterm grade has been released.',
            'type' => 'success',
            'is_read' => true,
            'read_at' => now()->subHour(),
        ]);

        $response = $this->actingAs($user)->getJson('/api/v1/notifications');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Notifications retrieved.',
            ])
            ->assertJsonPath('data.unread_count', 1)
            ->assertJsonCount(2, 'data.notifications');
    }

    public function test_filter_notifications_by_unread(): void
    {
        $user = User::factory()->create();

        Notification::create([
            'user_id' => $user->id,
            'title' => 'Unread Notice',
            'message' => 'Notice message',
            'type' => 'info',
            'is_read' => false,
        ]);

        Notification::create([
            'user_id' => $user->id,
            'title' => 'Read Notice',
            'message' => 'Notice message',
            'type' => 'info',
            'is_read' => true,
        ]);

        $response = $this->actingAs($user)->getJson('/api/v1/notifications?unread=true');

        $response->assertStatus(200)
            ->assertJsonCount(1, 'data.notifications')
            ->assertJsonPath('data.notifications.0.title', 'Unread Notice');
    }

    public function test_mark_notification_as_read_updates_database(): void
    {
        $user = User::factory()->create();

        $notif = Notification::create([
            'user_id' => $user->id,
            'title' => 'Unread Item',
            'message' => 'Notice message',
            'type' => 'info',
            'is_read' => false,
            'read_at' => null,
        ]);

        $response = $this->actingAs($user)->patchJson('/api/v1/notifications/'.$notif->id.'/read');

        $response->assertStatus(200)
            ->assertJsonPath('data.is_read', true)
            ->assertJsonPath('data.id', $notif->id);

        $this->assertDatabaseHas('notifications', [
            'id' => $notif->id,
            'is_read' => 1,
        ]);

        $this->assertNotNull($notif->fresh()->read_at);
    }

    public function test_delete_notification_removes_from_database(): void
    {
        $user = User::factory()->create();

        $notif = Notification::create([
            'user_id' => $user->id,
            'title' => 'Delete Me',
            'message' => 'Notice message',
            'type' => 'info',
        ]);

        $response = $this->actingAs($user)->deleteJson('/api/v1/notifications/'.$notif->id);

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Notification deleted.',
            ]);

        $this->assertDatabaseMissing('notifications', [
            'id' => $notif->id,
        ]);
    }

    public function test_user_cannot_access_or_modify_another_users_notification(): void
    {
        $user1 = User::factory()->create();
        $user2 = User::factory()->create();

        $notif = Notification::create([
            'user_id' => $user1->id,
            'title' => 'Secret User1 Notice',
            'message' => 'Private',
            'type' => 'info',
        ]);

        // user2 cannot view user1's notification (IDOR prevented)
        $responseShow = $this->actingAs($user2)->getJson('/api/v1/notifications/'.$notif->id);
        $responseShow->assertStatus(404);

        // user2 cannot mark user1's notification as read
        $responsePatch = $this->actingAs($user2)->patchJson('/api/v1/notifications/'.$notif->id.'/read');
        $responsePatch->assertStatus(404);

        // user2 cannot delete user1's notification
        $responseDelete = $this->actingAs($user2)->deleteJson('/api/v1/notifications/'.$notif->id);
        $responseDelete->assertStatus(404);
    }
}
