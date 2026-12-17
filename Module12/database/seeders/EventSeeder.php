<?php

namespace Database\Seeders;

use App\Models\Event;
use App\Models\EventRsvp;
use App\Models\User;
use Illuminate\Database\Seeder;

class EventSeeder extends Seeder
{
    public function run(): void
    {
        $admin = User::where('role', 'admin')->firstOrFail();
        $faculty = User::where('role', 'faculty')->first();
        $students = User::where('role', 'student')->get();

        $eventsData = [
            [
                'user_id' => $admin->id,
                'title' => 'University Foundation Week',
                'description' => 'Annual celebration featuring sports, cultural performances, and alumni homecoming.',
                'location' => 'Main Campus Grounds',
                'date' => now()->addDays(14)->toDateString(),
                'time_start' => '08:00:00',
                'time_end' => '22:00:00',
                'category' => 'University Event',
                'status' => 'upcoming',
                'capacity' => 2000,
                'is_free' => true,
                'registration_deadline' => now()->addDays(12)->toDateString(),
                'contact_email' => 'sao@university.edu',
            ],
            [
                'user_id' => $faculty->id,
                'title' => 'IT Summit: AI in the Real World',
                'description' => 'Annual IT Summit with industry keynote speakers, panel discussions, and live demos.',
                'location' => 'College of IT Auditorium',
                'date' => now()->addDays(30)->toDateString(),
                'time_start' => '08:00:00',
                'time_end' => '17:00:00',
                'category' => 'Academic',
                'status' => 'upcoming',
                'capacity' => 300,
                'is_free' => true,
                'registration_deadline' => now()->addDays(28)->toDateString(),
                'contact_email' => 'it.dept@university.edu',
            ],
            [
                'user_id' => $admin->id,
                'title' => 'Campus Job Fair',
                'description' => 'Connect with recruiters from 50+ companies. Bring your resume for on-the-spot interviews.',
                'location' => 'Student Center',
                'date' => now()->addDays(45)->toDateString(),
                'time_start' => '09:00:00',
                'time_end' => '16:00:00',
                'category' => 'Career',
                'status' => 'upcoming',
                'capacity' => 500,
                'is_free' => true,
                'registration_deadline' => now()->addDays(43)->toDateString(),
                'contact_email' => 'careers@university.edu',
            ],
        ];

        foreach ($eventsData as $data) {
            $event = Event::updateOrCreate(['title' => $data['title']], $data);
            // Seed RSVPs for Foundation Week (demonstrates many-to-many)
            if (str_contains($event->title, 'Foundation')) {
                foreach ($students as $student) {
                    EventRsvp::firstOrCreate(
                        ['user_id' => $student->id, 'event_id' => $event->id],
                        ['status' => 'confirmed', 'rsvp_at' => now()]
                    );
                }
            }
        }

        if ($this->command) {
            $this->command->info('✅ Events seeded with sample RSVPs.');
        }
    }
}
