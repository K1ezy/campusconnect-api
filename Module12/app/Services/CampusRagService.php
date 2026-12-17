<?php

namespace App\Services;

use App\Models\Announcement;
use App\Models\Event;
use App\Models\EventRsvp;
use App\Models\Notification;
use App\Models\Schedule;
use App\Models\Student;
use App\Models\User;

class CampusRagService
{
    /**
     * Classify user message into a domain scope and specific retrieval intents.
     *
     * @return array{scope: string, intents: array<int, string>}
     */
    public function classify(string $message): array
    {
        $lower = strtolower(trim($message));
        $intents = [];

        $intentPatterns = [
            'rsvp' => ['rsvp', 'register for event', 'join event', 'sign up for event', 'book a seat', 'reserve a seat'],
            'events' => ['event', 'events', 'activity', 'activities', 'happening', 'coming up', 'summit', 'job fair', 'foundation week', 'upcoming'],
            'announcements' => ['announcement', 'announcements', 'news', 'notice', 'notices', 'memo', 'advisory', 'updates', 'latest campus'],
            'schedules' => ['schedule', 'schedules', 'class', 'classes', 'timetable', 'room', 'instructor', 'my subjects'],
            'notifications' => ['notification', 'notifications', 'alert', 'alerts', 'unread'],
            'students' => ['student directory', 'students tab', 'how many students', 'add student', 'edit student', 'delete student', 'student list', 'student crud', 'student record'],
            'enrollment' => ['enroll', 'enrollment', 'enrol', 'registrar', 'prospectus', 'clearance', 'semester'],
            'scholarships' => ['scholarship', 'scholarships', 'financial aid', 'tuition', 'oss', 'grant'],
            'library' => ['library', 'borrow book', 'books', 'reading room'],
            'wifi_it' => ['wifi', 'wi-fi', 'internet', 'help desk', 'mis', 'it office', 'password reset'],
            'grades' => ['grade', 'grades', 'gpa', 'transcript', 'tor', 'portal'],
            'app_overview' => ['campusconnect', 'campus connect', 'what can you do', 'what tabs', 'features', 'how does this app work', 'help me use'],
            'study_help' => [
                'study', 'exam', 'midterm', 'final', 'quiz', 'review', 'explain', 'concept', 'algorithm',
                'data structure', 'binary search', 'tree', 'graph', 'sql', 'database', 'laravel', 'flutter',
                'dart', 'php', 'java', 'python', 'c++', 'programming', 'networking', 'operating system',
                'math', 'calculus', 'statistics', 'physics', 'essay outline', 'research', 'thesis', 'homework',
                'practice question', 'flashcard', 'procrastination', 'time management', 'notes', 'summarize',
            ],
        ];

        foreach ($intentPatterns as $intent => $keywords) {
            foreach ($keywords as $keyword) {
                if (str_contains($lower, $keyword)) {
                    $intents[] = $intent;
                    break;
                }
            }
        }

        // Pure greeting check (e.g. "hello", "good morning", "hi campus!")
        $cleanGreeting = preg_replace('/[^a-z\s]/', '', $lower) ?? $lower;
        $cleanGreeting = trim((string) preg_replace('/\s+/', ' ', $cleanGreeting));
        $greetingPhrases = [
            'hi', 'hello', 'hey', 'good morning', 'good afternoon', 'good evening',
            'hello good morning', 'hello goodmorning', 'hi good morning', 'goodmorning',
            'kamusta', 'kumusta', 'yo', 'sup', 'thanks', 'thank you',
        ];
        if ($intents === [] && in_array($cleanGreeting, $greetingPhrases, true)) {
            return ['scope' => 'greeting', 'intents' => ['app_overview']];
        }

        // Clear off-topic check (only when no campus/app/study intent matched)
        if ($intents === []) {
            $offTopicKeywords = [
                'recipe', 'cook', 'bake', 'cake', 'pasta', 'pizza', 'burger', 'restaurant',
                'movie', 'netflix', 'anime', 'kdrama', 'celebrity', 'gossip', 'horoscope', 'zodiac',
                'betting', 'lottery', 'crypto price', 'bitcoin', 'stock tip', 'forex',
                'tell me a joke', 'write a poem', 'love letter', 'dating advice', 'weather in',
                'who won the game', 'nba', 'fifa', 'valorant', 'minecraft', 'fortnite',
            ];
            foreach ($offTopicKeywords as $keyword) {
                if (str_contains($lower, $keyword)) {
                    return ['scope' => 'off_topic', 'intents' => []];
                }
            }

            // Ambiguous general prompt without clear campus keywords: treat as general campus/study help
            return ['scope' => 'app_help', 'intents' => ['app_overview']];
        }

        $liveDataIntents = ['events', 'announcements', 'schedules', 'notifications', 'students'];
        if (array_intersect($intents, $liveDataIntents) !== []) {
            return ['scope' => 'campus_data', 'intents' => $intents];
        }

        if ($intents === ['study_help']) {
            return ['scope' => 'study_help', 'intents' => $intents];
        }

        return ['scope' => 'app_help', 'intents' => $intents];
    }

    /**
     * Selectively retrieve ONLY the live DB records and verified knowledge blocks relevant to the prompt.
     *
     * @return array{
     *   scope: string,
     *   intents: array<int, string>,
     *   sections: array<int, array{title: string, body: string}>,
     *   strict_live_db: bool,
     *   db_facts: array<string, mixed>
     * }
     */
    public function retrieve(User $user, string $message): array
    {
        $classification = $this->classify($message);
        $scope = $classification['scope'];
        $intents = $classification['intents'];

        if ($scope === 'off_topic') {
            return [
                'scope' => 'off_topic',
                'intents' => [],
                'sections' => [],
                'strict_live_db' => false,
                'db_facts' => [],
            ];
        }

        $sections = [];
        $dbFacts = [];
        $today = now()->toDateString();

        // 1. Live Events (strictly separated from Announcements!)
        if (in_array('events', $intents, true) || in_array('rsvp', $intents, true)) {
            $events = Event::query()
                ->upcoming()
                ->orderBy('date')
                ->limit(5)
                ->get(['id', 'title', 'date', 'location', 'capacity', 'is_free', 'registration_deadline', 'category']);

            $userRsvpIds = EventRsvp::query()
                ->where('user_id', $user->id)
                ->pluck('event_id')
                ->all();

            $dbFacts['upcoming_events'] = $events;
            $dbFacts['user_rsvp_ids'] = $userRsvpIds;

            if ($events->isEmpty()) {
                $sections[] = [
                    'title' => "Upcoming Campus Events (authoritative live database as of {$today})",
                    'body' => 'NONE currently scheduled. State clearly that there are no upcoming campus events listed right now. Do NOT cite announcements or past dates as upcoming events.',
                ];
            } else {
                $lines = $events->map(function ($e) use ($userRsvpIds) {
                    $deadline = $e->registration_deadline ? ", RSVP deadline: {$e->registration_deadline->toDateString()}" : '';
                    $price = $e->is_free ? 'Free' : 'Paid';
                    $rsvpTag = in_array($e->id, $userRsvpIds, true) ? ' [Already RSVPed]' : '';

                    return "- {$e->title} | Date: {$e->date?->toDateString()} | Location: {$e->location} | {$price}, {$e->seats_available} seats left{$deadline}{$rsvpTag}";
                })->implode("\n");

                $sections[] = [
                    'title' => "Upcoming Campus Events (authoritative live database as of {$today})",
                    'body' => $lines,
                ];
            }
        }

        // 2. RSVP Workflow Knowledge (always injected on RSVP intent, even when 0 events exist!)
        if (in_array('rsvp', $intents, true)) {
            $sections[] = [
                'title' => 'Verified CampusConnect RSVP Rules & App Help',
                'body' => (string) config('campus_knowledge.rsvp_help'),
            ];
        }

        // 3. Live Announcements (ONLY injected when user asks about announcements or a notice-backed campus topic)
        if (in_array('announcements', $intents, true)) {
            $announcements = Announcement::query()
                ->active()
                ->latest()
                ->limit(5)
                ->get(['title', 'category', 'priority', 'body']);

            $dbFacts['announcements'] = $announcements;

            if ($announcements->isEmpty()) {
                $sections[] = [
                    'title' => "Active Campus Announcements (authoritative live database as of {$today})",
                    'body' => 'NONE currently active.',
                ];
            } else {
                $lines = $announcements->map(function ($a) {
                    $excerpt = mb_substr(trim((string) $a->body), 0, 140);

                    return "- [{$a->category}] {$a->title}: {$excerpt}";
                })->implode("\n");

                $sections[] = [
                    'title' => "Active Campus Announcements (authoritative live database as of {$today})",
                    'body' => $lines,
                ];
            }
        }

        // 4. Authenticated User's Class Schedule
        if (in_array('schedules', $intents, true)) {
            $schedules = Schedule::query()
                ->where('user_id', $user->id)
                ->limit(8)
                ->get(['day', 'time_start', 'time_end', 'subject_code', 'subject_name', 'room', 'instructor']);

            $dbFacts['schedules'] = $schedules;

            $body = $schedules->isEmpty()
                ? 'No class schedule records found for your account.'
                : $schedules->map(
                    fn ($s) => "- {$s->day} {$s->time_start}-{$s->time_end}: {$s->subject_code} ({$s->subject_name}) in {$s->room}"
                )->implode("\n");

            $sections[] = [
                'title' => 'Your Class Schedule (authoritative live database)',
                'body' => $body."\nNote: The current Module 16 client has Students and AI Assistant tabs; full Schedule tab is in Module 14 / API (/api/v1/schedules).",
            ];
        }

        // 5. Authenticated User's Unread Notifications
        if (in_array('notifications', $intents, true)) {
            $notifications = Notification::query()
                ->where('user_id', $user->id)
                ->where('is_read', false)
                ->latest()
                ->limit(5)
                ->get(['title', 'body', 'type']);

            $dbFacts['notifications'] = $notifications;

            $body = $notifications->isEmpty()
                ? 'You have no unread notifications.'
                : $notifications->map(fn ($n) => "- [{$n->type}] {$n->title}: ".mb_substr((string) $n->body, 0, 120))->implode("\n");

            $sections[] = [
                'title' => 'Your Unread Notifications (authoritative live database)',
                'body' => $body,
            ];
        }

        // 6. Students Directory Count + CRUD Help (no private PII)
        if (in_array('students', $intents, true)) {
            $count = Student::count();
            $dbFacts['student_count'] = $count;

            $sections[] = [
                'title' => 'Students Directory (live count + app help)',
                'body' => "Total students currently in directory: {$count}.\n".config('campus_knowledge.students_crud'),
            ];
        }

        // 7. Curated Campus Knowledge Blocks for matched non-DB topics
        $kbTopics = ['enrollment', 'scholarships', 'library', 'wifi_it', 'grades', 'app_overview', 'study_help'];
        foreach ($kbTopics as $topic) {
            if (in_array($topic, $intents, true)) {
                $content = (string) config("campus_knowledge.{$topic}", '');
                if ($content !== '') {
                    $sections[] = [
                        'title' => 'Verified CampusConnect Knowledge ('.str_replace('_', ' ', $topic).')',
                        'body' => $content,
                    ];
                }
            }
        }

        // Keyword-matched active announcements ONLY for office topics (enrollment, library, wifi_it, scholarships)
        if (! in_array('announcements', $intents, true) && ! in_array('events', $intents, true)) {
            $noticeKeywords = [
                'enrollment' => 'enroll',
                'scholarships' => 'scholarship',
                'library' => 'library',
                'wifi_it' => 'wifi',
            ];
            foreach ($noticeKeywords as $intentKey => $term) {
                if (in_array($intentKey, $intents, true)) {
                    $matched = Announcement::query()
                        ->active()
                        ->where(function ($q) use ($term) {
                            $q->where('title', 'like', "%{$term}%")
                                ->orWhere('body', 'like', "%{$term}%");
                        })
                        ->latest()
                        ->limit(2)
                        ->get(['title', 'body']);

                    if ($matched->isNotEmpty()) {
                        $lines = $matched->map(fn ($a) => "- {$a->title}: ".mb_substr((string) $a->body, 0, 140))->implode("\n");
                        $sections[] = [
                            'title' => "Related Active Campus Notice ({$intentKey})",
                            'body' => $lines,
                        ];
                    }
                }
            }
        }

        $strictLiveDb = array_intersect($intents, ['events', 'announcements', 'schedules', 'notifications']) !== []
            && ! in_array('study_help', $intents, true);

        return [
            'scope' => $scope,
            'intents' => $intents,
            'sections' => $sections,
            'strict_live_db' => $strictLiveDb,
            'db_facts' => $dbFacts,
        ];
    }

    /**
     * Build a focused, Gemma-4-friendly system prompt from retrieved context only.
     *
     * @param  array{scope: string, intents: array<int, string>, sections: array<int, array{title: string, body: string}>}  $rag
     */
    public function buildSystemPrompt(User $user, array $rag): string
    {
        $today = now()->toDateString();
        $role = $user->role ?? 'student';

        $lines = [
            'You are "Campus", the official AI assistant for NEMSU CampusConnect.',
            "Today's date is {$today}. You are speaking with {$user->name} (role: {$role}).",
            'Domain scope: Answer only CampusConnect app questions, NEMSU campus topics, and academic study help. Politely redirect unrelated off-topic requests back to campus or study topics.',
            'Strict grounding rules:',
            '1. Treat the Verified Live Context below as the SOLE source of truth for current records, overriding anything from earlier messages.',
            '2. Never fabricate dates, deadlines, events, or UI buttons that are not in the Verified Live Context.',
            '3. If Upcoming Campus Events says NONE, say there are no upcoming events right now — never present announcements or past dates as upcoming events.',
            '4. If asked how a workflow like RSVP works, answer using the Verified App Help even when there are no events currently listed.',
            '5. Uphold academic integrity (explain concepts, never do graded exams/plagiarism) and protect student privacy.',
            'Formatting rule: Respond concisely in PLAIN TEXT only. Use simple "- " bullets if listing items. Do NOT use Markdown bold (**text**), italics, or # headings.',
        ];

        foreach ($rag['sections'] as $section) {
            $lines[] = '';
            $lines[] = "{$section['title']}:";
            $lines[] = $section['body'];
        }

        return implode("\n", $lines);
    }

    /**
     * Strip stray Markdown markers so Flutter plain Text bubbles render cleanly.
     */
    public function sanitizeOutput(string $text): string
    {
        // Convert bold/italic markdown (**word**, __word__) to plain text
        $clean = preg_replace('/\*\*(.+?)\*\*/s', '$1', $text) ?? $text;
        $clean = preg_replace('/__(.+?)__/s', '$1', $clean) ?? $clean;
        // Strip leading markdown headings (### Title -> Title)
        $clean = preg_replace('/^[ \t]*#{1,6}[ \t]+/m', '', $clean) ?? $clean;
        // Normalize markdown "*   " bullets to clean "• " bullets
        $clean = preg_replace('/^[ \t]*\*[ \t]+/m', '• ', $clean) ?? $clean;
        // Collapse excessive blank lines
        $clean = preg_replace("/\n{3,}/", "\n\n", $clean) ?? $clean;

        return trim($clean);
    }

    /**
     * Return intent-aware follow-up chips that never repeat the user's just-sent question.
     *
     * @param  array<int, string>  $intents
     * @return array<int, string>
     */
    public function suggestionsFor(array $intents, string $normalizedMessage): array
    {
        $pool = match (true) {
            in_array('rsvp', $intents, true) => [
                'What events are coming up?',
                'What are the latest announcements?',
                'How do I manage students?',
            ],
            in_array('events', $intents, true) => [
                'How do I RSVP?',
                'What are the latest announcements?',
                'Show my class schedule',
            ],
            in_array('announcements', $intents, true) => [
                'What events are coming up?',
                'When is enrollment?',
                'How do I connect to WiFi?',
            ],
            in_array('enrollment', $intents, true) => [
                'What are the latest announcements?',
                'Tell me about scholarships',
                'Show my class schedule',
            ],
            in_array('study_help', $intents, true) => [
                'Create a 3-day review schedule',
                'Give me 3 practice questions',
                'What events are coming up?',
            ],
            default => [
                'What events are coming up?',
                'What are the latest announcements?',
                'How do I RSVP?',
                'When is enrollment?',
            ],
        };

        $normInput = preg_replace('/[^a-z0-9]+/', '', strtolower($normalizedMessage)) ?? '';
        $filtered = array_values(array_filter($pool, function (string $chip) use ($normInput) {
            $normChip = preg_replace('/[^a-z0-9]+/', '', strtolower($chip)) ?? '';

            return $normChip !== $normInput && ! str_contains($normInput, $normChip);
        }));

        return array_slice($filtered, 0, 3);
    }
}
