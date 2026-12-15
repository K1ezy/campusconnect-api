<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_user_can_register_with_confirmed_password(): void
    {
        $response = $this->postJson('/api/v1/auth/register', [
            'name' => 'Test Student',
            'email' => 'newstudent@university.edu',
            'password' => 'SecurePass123!',
            'password_confirmation' => 'SecurePass123!',
            'student_id' => '2025-00001',
        ]);

        $response->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Account created successfully. Welcome to CampusConnect!',
            ])
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'user' => ['id', 'name', 'email', 'student_id', 'role', 'created_at', 'updated_at'],
                    'token',
                    'token_type',
                ],
            ]);

        $this->assertDatabaseHas('users', [
            'email' => 'newstudent@university.edu',
            'student_id' => '2025-00001',
            'role' => 'student',
        ]);

        // Ensure password is not exposed in JSON
        $this->assertArrayNotHasKey('password', $response->json('data.user'));
    }

    public function test_registration_fails_on_duplicate_email(): void
    {
        User::factory()->create([
            'email' => 'test@university.edu',
        ]);

        $response = $this->postJson('/api/v1/auth/register', [
            'name' => 'Duplicate Student',
            'email' => 'test@university.edu',
            'password' => 'SecurePass123!',
            'password_confirmation' => 'SecurePass123!',
        ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['email']);
    }

    public function test_admin_can_register_new_admin_who_can_login_and_create_announcement(): void
    {
        $existingAdmin = User::factory()->create(['role' => 'admin']);
        $existingAdminToken = $existingAdmin->createToken('admin-bootstrap', ['*'])->plainTextToken;

        $registrationResponse = $this->withHeader('Authorization', 'Bearer '.$existingAdminToken)
            ->postJson('/api/v1/auth/register-admin', [
                'name' => 'New Administrator',
                'email' => 'newadmin@university.edu',
                'password' => 'Admin123!',
                'password_confirmation' => 'Admin123!',
                'role' => 'student',
            ]);

        $registrationResponse->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Administrator account created successfully.',
                'data' => [
                    'user' => [
                        'name' => 'New Administrator',
                        'email' => 'newadmin@university.edu',
                        'student_id' => null,
                        'role' => 'admin',
                    ],
                ],
            ]);

        $this->assertDatabaseHas('users', [
            'email' => 'newadmin@university.edu',
            'role' => 'admin',
            'student_id' => null,
        ]);

        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'email' => 'newadmin@university.edu',
            'password' => 'Admin123!',
        ]);

        $loginResponse->assertOk()
            ->assertJsonPath('data.user.role', 'admin');

        $newAdminToken = $loginResponse->json('data.token');
        $this->app['auth']->forgetGuards();

        $this->withHeader('Authorization', 'Bearer '.$newAdminToken)
            ->postJson('/api/v1/announcements', [
                'title' => 'New administrator announcement',
                'body' => 'This announcement was created by the newly registered administrator.',
                'category' => 'campus',
                'priority' => 'high',
                'is_pinned' => true,
            ])->assertStatus(201)
            ->assertJson([
                'success' => true,
                'message' => 'Announcement created successfully.',
            ]);

        $this->assertDatabaseHas('announcements', [
            'title' => 'New administrator announcement',
            'user_id' => $registrationResponse->json('data.user.id'),
        ]);
    }

    public function test_student_cannot_register_an_admin(): void
    {
        $student = User::factory()->create(['role' => 'student']);
        $studentToken = $student->createToken('student', ['announcements:read'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$studentToken)
            ->postJson('/api/v1/auth/register-admin', [
                'name' => 'Unauthorized Administrator',
                'email' => 'unauthorized-admin@university.edu',
                'password' => 'Admin123!',
                'password_confirmation' => 'Admin123!',
            ])->assertForbidden();

        $this->assertDatabaseMissing('users', [
            'email' => 'unauthorized-admin@university.edu',
        ]);
    }

    public function test_unauthenticated_user_cannot_register_an_admin(): void
    {
        $this->postJson('/api/v1/auth/register-admin', [
            'name' => 'Unauthenticated Administrator',
            'email' => 'unauthenticated-admin@university.edu',
            'password' => 'Admin123!',
            'password_confirmation' => 'Admin123!',
        ])->assertUnauthorized();

        $this->assertDatabaseMissing('users', [
            'email' => 'unauthenticated-admin@university.edu',
        ]);
    }

    public function test_user_can_login_with_valid_credentials(): void
    {
        $user = User::factory()->create([
            'email' => 'student@university.edu',
            'password' => bcrypt('password123'),
        ]);

        $response = $this->postJson('/api/v1/auth/login', [
            'email' => 'student@university.edu',
            'password' => 'password123',
        ]);

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => "Login successful. Welcome back, {$user->name}!",
                'data' => [
                    'token_type' => 'Bearer',
                ],
            ])
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'user' => ['id', 'name', 'email', 'role', 'student_id'],
                    'token',
                    'token_type',
                ],
            ]);

        // Verify password is not exposed in response
        $this->assertArrayNotHasKey('password', $response->json('data.user'));
    }

    public function test_login_revokes_old_tokens_for_single_session_enforcement(): void
    {
        $user = User::factory()->create([
            'email' => 'student@university.edu',
            'password' => bcrypt('password123'),
        ]);

        // Pre-create old token
        $user->createToken('old-session');
        $this->assertEquals(1, $user->tokens()->count());

        // Login again
        $this->postJson('/api/v1/auth/login', [
            'email' => 'student@university.edu',
            'password' => 'password123',
        ])->assertStatus(200);

        // Exactly 1 new token should exist (old one revoked)
        $this->assertEquals(1, $user->fresh()->tokens()->count());
    }

    public function test_login_fails_with_generic_message_on_invalid_credentials(): void
    {
        User::factory()->create([
            'email' => 'student@university.edu',
            'password' => bcrypt('password123'),
        ]);

        // Wrong password
        $this->postJson('/api/v1/auth/login', [
            'email' => 'student@university.edu',
            'password' => 'wrongpassword',
        ])->assertStatus(401)
            ->assertJson([
                'success' => false,
                'message' => 'Invalid credentials. Please check your email and password.',
            ]);

        // Non-existent email (must return same error to prevent user enumeration)
        $this->postJson('/api/v1/auth/login', [
            'email' => 'nobody@university.edu',
            'password' => 'password123',
        ])->assertStatus(401)
            ->assertJson([
                'success' => false,
                'message' => 'Invalid credentials. Please check your email and password.',
            ]);
    }

    public function test_authenticated_user_can_get_profile(): void
    {
        $user = User::factory()->create([
            'name' => 'Profile User',
            'email' => 'profile@university.edu',
            'role' => 'student',
            'student_id' => '2025-00123',
        ]);

        $token = $user->createToken('campusconnect-mobile')->plainTextToken;

        $response = $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson('/api/v1/auth/me');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Profile retrieved successfully.',
                'data' => [
                    'id' => $user->id,
                    'name' => 'Profile User',
                    'email' => 'profile@university.edu',
                    'role' => 'student',
                    'student_id' => '2025-00123',
                ],
            ]);

        $this->assertArrayNotHasKey('password', $response->json('data'));
    }

    public function test_authenticated_user_can_update_profile(): void
    {
        $user = User::factory()->create([
            'name' => 'Original Name',
            'student_id' => '2025-00001',
        ]);

        $token = $user->createToken('campusconnect-mobile')->plainTextToken;

        $response = $this->withHeader('Authorization', 'Bearer '.$token)
            ->putJson('/api/v1/auth/profile', [
                'name' => 'Updated Name',
                'student_id' => '2025-99999',
            ]);

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Profile updated successfully.',
                'data' => [
                    'name' => 'Updated Name',
                    'student_id' => '2025-99999',
                ],
            ]);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Updated Name',
            'student_id' => '2025-99999',
        ]);
    }

    public function test_authenticated_user_can_logout_single_device(): void
    {
        $user = User::factory()->create();
        $token1 = $user->createToken('device-1')->plainTextToken;
        $token2 = $user->createToken('device-2')->plainTextToken;

        $this->assertEquals(2, $user->tokens()->count());

        $response = $this->withHeader('Authorization', 'Bearer '.$token1)
            ->postJson('/api/v1/auth/logout');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Logged out successfully. Your session has been ended.',
            ]);

        // Device 1 token revoked, device 2 still active
        $this->assertEquals(1, $user->fresh()->tokens()->count());

        // Flush auth guard cache for next HTTP request
        $this->app['auth']->forgetGuards();

        // Old token cannot access /me
        $this->withHeader('Authorization', 'Bearer '.$token1)
            ->getJson('/api/v1/auth/me')
            ->assertStatus(401);
    }

    public function test_authenticated_user_can_logout_all_devices(): void
    {
        $user = User::factory()->create();
        $token1 = $user->createToken('device-1')->plainTextToken;
        $user->createToken('device-2');
        $user->createToken('device-3');

        $this->assertEquals(3, $user->tokens()->count());

        $response = $this->withHeader('Authorization', 'Bearer '.$token1)
            ->postJson('/api/v1/auth/logout-all');

        $response->assertStatus(200)
            ->assertJson([
                'success' => true,
                'message' => 'Logged out from 3 device(s) successfully.',
            ]);

        // All tokens revoked
        $this->assertEquals(0, $user->fresh()->tokens()->count());
    }

    public function test_login_issues_role_scoped_tokens(): void
    {
        foreach (['student', 'faculty', 'admin'] as $role) {
            $user = User::factory()->create([
                'role' => $role,
                'password' => bcrypt('password123'),
            ]);

            $this->postJson('/api/v1/auth/login', [
                'email' => $user->email,
                'password' => 'password123',
            ])->assertOk();

            $abilities = $user->tokens()->first()->abilities;
            $this->assertSame($role === 'admin', in_array('*', $abilities));
            $this->assertSame($role === 'student', in_array('schedule:read', $abilities));
            $this->assertSame($role === 'faculty', in_array('events:write', $abilities));
        }
    }

    public function test_bearer_token_without_required_ability_is_forbidden(): void
    {
        $faculty = User::factory()->create(['role' => 'faculty']);
        $token = $faculty->createToken('limited', ['events:read'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->postJson('/api/v1/events', [
                'title' => 'Restricted event',
            ])->assertForbidden();

        $this->assertDatabaseMissing('events', ['title' => 'Restricted event']);
    }
}
