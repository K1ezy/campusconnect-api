import 'package:campusconnect/models/announcement.dart';
import 'package:campusconnect/models/event.dart';
import 'package:campusconnect/models/notification.dart';
import 'package:campusconnect/models/schedule.dart';
import 'package:campusconnect/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Announcement.fromJson parses API fields and defaults', () {
    final a = Announcement.fromJson({
      'id': 1,
      'title': 'Test',
      'body': 'Body text',
      'category': 'Academic',
      'priority': 'high',
      'is_pinned': true,
      'created_at': '2025-08-01 10:00:00',
    });

    expect(a.title, 'Test');
    expect(a.isPinned, true);
    expect(a.priority, 'high');
  });

  test('Event.fromJson parses computed RSVP fields', () {
    final event = Event.fromJson({
      'id': 7,
      'title': 'Campus Week',
      'description': 'Activities',
      'location': 'Main Hall',
      'date': '2026-11-01',
      'time_start': '09:00:00',
      'category': 'University',
      'capacity': 5,
      'rsvp_count': 3,
      'seats_available': 2,
      'is_full': false,
      'is_free': true,
    });

    expect(event.rsvpCount, 3);
    expect(event.seatsAvailable, 2);
    expect(event.isFull, false);
  });

  test('ScheduleData.fromJson parses nested weekly_schedule', () {
    final schedule = ScheduleData.fromJson({
      'student': {'id': 3, 'name': 'Juan dela Cruz'},
      'weekly_schedule': [
        {
          'day': 'Monday',
          'classes': [
            {
              'subject_code': 'CS101',
              'subject_name': 'Programming',
              'time_start': '08:00:00',
              'time_end': '09:00:00',
              'room': 'Lab 1',
            },
          ],
        },
      ],
      'summary': {'total_subjects': 1, 'total_units': 3},
    });

    expect(schedule.student['name'], 'Juan dela Cruz');
    expect(schedule.weeklySchedule.single.classes.single['subject_code'], 'CS101');
    expect(schedule.summary['total_units'], 3);
  });

  test('AppNotification.fromJson parses unread state', () {
    final n = AppNotification.fromJson({
      'id': 4,
      'title': 'Reminder',
      'message': 'Class starts soon.',
      'type': 'schedule',
      'is_read': false,
      'created_at': '2026-11-04T08:00:00Z',
    });

    expect(n.isRead, false);
    expect(n.type, 'schedule');
  });

  testWidgets('placeholder LoginScreen validates empty token', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.tap(find.text('Save Token & Continue'));
    await tester.pump();

    expect(find.text('Paste a Bearer token first.'), findsOneWidget);
  });
}
