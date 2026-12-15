<?php

namespace App\Models;

use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * The attributes that are mass assignable.
     *
     * @var array<int, string>
     */
    protected $fillable = [
        'name',
        'email',
        'password',
        'student_id',
        'role',
        'profile_photo',
    ];

    /**
     * The attributes that should be hidden for serialization.
     *
     * @var array<int, string>
     */
    protected $hidden = [
        'password',
        'remember_token',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }

    /**
     * Announcements posted by this user.
     */
    public function announcements()
    {
        return $this->hasMany(Announcement::class);
    }

    /**
     * Events organized by this user.
     */
    public function organizedEvents()
    {
        return $this->hasMany(Event::class);
    }

    /**
     * Events this user RSVPed to (many-to-many via event_rsvps).
     */
    public function rsvpedEvents()
    {
        return $this->belongsToMany(Event::class, 'event_rsvps')
            ->withPivot('status', 'rsvp_at')
            ->withTimestamps();
    }

    /**
     * Weekly schedules for this user.
     */
    public function schedules()
    {
        return $this->hasMany(Schedule::class);
    }

    /**
     * System notifications for this user.
     */
    public function notifications()
    {
        return $this->hasMany(Notification::class);
    }

    /**
     * AI chatbot messages by this user.
     */
    public function chatbotMessages()
    {
        return $this->hasMany(ChatbotMessage::class);
    }

    /**
     * Role check helpers for RBAC.
     */
    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isFaculty(): bool
    {
        return $this->role === 'faculty';
    }

    public function isStudent(): bool
    {
        return $this->role === 'student';
    }

    public function isStaff(): bool
    {
        return in_array($this->role, ['admin', 'faculty']);
    }
}
