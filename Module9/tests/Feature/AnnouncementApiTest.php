<?php

namespace Tests\Feature;

use Tests\TestCase;

class AnnouncementApiTest extends TestCase
{
    /**
     * Test Health Check Endpoint.
     */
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

    /**
     * Test List Announcements returns 200 and array of 3 items.
     */
    public function test_list_announcements_returns_array_of_items(): void
    {
        $response = $this->getJson('/api/v1/announcements');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Announcements retrieved successfully.',
            ])
            ->assertJsonCount(3, 'data')
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    '*' => ['id', 'title', 'body', 'category', 'posted_by', 'posted_at'],
                ],
            ]);
    }

    /**
     * Test Show One Announcement returns 200 and single item.
     */
    public function test_show_single_announcement_returns_item(): void
    {
        $response = $this->getJson('/api/v1/announcements/1');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Announcement retrieved successfully.',
                'data' => [
                    'id' => 1,
                    'title' => 'Enrollment for Second Semester Now Open',
                    'category' => 'Academic',
                ],
            ]);
    }

    /**
     * Test Show Missing Announcement returns 404 and error message.
     */
    public function test_show_missing_announcement_returns_404(): void
    {
        $response = $this->getJson('/api/v1/announcements/99');

        $response->assertStatus(404)
            ->assertJson([
                'success' => false,
                'message' => 'Announcement not found.',
            ]);
    }

    /**
     * Test Create Announcement returns 201 and new item.
     */
    public function test_create_announcement_returns_201_and_new_item(): void
    {
        $payload = [
            'title' => 'Campus Blood Donation Drive',
            'body' => 'Red Cross is hosting a blood donation camp in the clinic.',
            'category' => 'Community',
        ];

        $response = $this->postJson('/api/v1/announcements', $payload);

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Announcement created successfully.',
                'data' => [
                    'id' => 4,
                    'title' => 'Campus Blood Donation Drive',
                    'body' => 'Red Cross is hosting a blood donation camp in the clinic.',
                    'category' => 'Community',
                    'posted_by' => 'Demo User',
                ],
            ]);
    }

    /**
     * Test Create Announcement without title returns 422 and validation errors.
     */
    public function test_create_announcement_without_title_returns_422(): void
    {
        $payload = [
            'body' => 'Missing title test.',
            'category' => 'Test',
        ];

        $response = $this->postJson('/api/v1/announcements', $payload);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['title']);
    }

    /**
     * Test Delete Announcement returns 200.
     */
    public function test_delete_announcement_returns_200(): void
    {
        $response = $this->deleteJson('/api/v1/announcements/1');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Announcement #1 deleted successfully.',
            ]);
    }
}
