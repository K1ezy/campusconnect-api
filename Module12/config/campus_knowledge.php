<?php

return [
    'app_overview' => implode("\n", [
        'CampusConnect is the official NEMSU student portal and mobile/web application.',
        'Current Module 16 client tabs: Students (search, pagination, create/view/edit/delete student records with Hive offline cache) and AI Assistant (this chat with server-proxied AI, prompt templates, conversation history, and safety guardrails).',
        'Full CampusConnect backend API & Module 14 client also support Announcements, Events + RSVP, Class Schedules, Notifications, and Account/Profile management.',
    ]),

    'rsvp_help' => implode("\n", [
        'How Event RSVP works in CampusConnect:',
        '- Requires signing in with a student/faculty/admin account (Sanctum token with events:rsvp permission).',
        '- Backend endpoint: POST /api/v1/events/{id}/rsvp (available via the Events screen in the full Module 14 client or API clients like Bruno/Postman).',
        '- Rules enforced automatically by the server: one RSVP per user per event (duplicate returns 409), available seat capacity check (full event returns 409), and registration deadline check (closed event returns 422).',
        '- Important UI note: the current Module 16 mobile/web client only shows the Students and AI Assistant tabs and does not have an in-app Events/RSVP button yet.',
    ]),

    'students_crud' => implode("\n", [
        'Students Directory (Students tab in Module 16):',
        '- Search students by name, email, course, or student number using the top search bar.',
        '- Scroll down for infinite-scroll pagination (10 per page) and pull down to refresh.',
        '- Tap "Add Student" to create a record, tap a student to view details, or use Edit/Delete icons (optimistic delete with automatic rollback on failure).',
        '- Page 1 is cached offline with Hive so you can still view students when temporarily offline.',
    ]),

    'enrollment' => implode("\n", [
        'Campus Enrollment Guidance:',
        '- Official enrollment schedules, forms, and clearance requirements are handled by the NEMSU Registrar Office.',
        '- Typical checklist: student ID, academic clearance, prospectus/evaluation form, and proof of enrollment/assessment.',
        '- Always verify exact enrollment deadlines with the Registrar Office or official announcements.',
    ]),

    'scholarships' => implode("\n", [
        'Scholarships & Financial Aid:',
        '- Managed by the Office of Student Services (OSS) / Scholarship Office.',
        '- Common programs include Academic Excellence, Financial Assistance, and Sports/Cultural scholarships.',
        '- Contact the OSS directly for current eligibility criteria, required documents, and application deadlines.',
    ]),

    'library' => implode("\n", [
        'University Library:',
        '- Check the University Library for current operating hours, book borrowing limits, and digital research access.',
        '- Bring your validated student ID when borrowing books or entering during extended exam-week hours.',
    ]),

    'wifi_it' => implode("\n", [
        'Campus WiFi & IT Support:',
        '- Contact the campus IT Help Desk / MIS office for WiFi account activation, password resets, or connectivity issues.',
        '- Never share your CampusConnect or campus WiFi password with anyone.',
    ]),

    'grades' => implode("\n", [
        'Grades & GPA:',
        '- Official grades and GPA are available through the official NEMSU Student Portal and Registrar Office.',
        '- For privacy protection, Campus cannot access or look up individual grades or other students\' academic records.',
    ]),

    'study_help' => implode("\n", [
        'Academic Study Help:',
        '- Campus can explain course concepts, walk through examples, suggest study plans, and generate practice questions.',
        '- Academic integrity rule: Campus will not complete graded exams, write graded submissions for you, or assist with plagiarism.',
    ]),

    'off_topic_redirect' => 'I am Campus, the NEMSU CampusConnect assistant. I can help with CampusConnect features, upcoming campus events, announcements, schedules, enrollment, scholarships, library, WiFi, and academic study questions — but I cannot help with unrelated off-topic requests. What campus or study topic can I help you with?',
];
