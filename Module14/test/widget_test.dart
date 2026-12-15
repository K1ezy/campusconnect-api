import 'package:campusconnect/main.dart';
import 'package:campusconnect/models/notification.dart';
import 'package:campusconnect/models/schedule.dart';
import 'package:campusconnect/services/auth_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('first launch moves from splash to login', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const CampusConnectApp());
    await tester.pumpAndSettle();

    expect(find.text('Sign in to your account'), findsOneWidget);
  });

  testWidgets('login checks required fields before sending a request', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const CampusConnectApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log In'));
    await tester.pump();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('registration rejects mismatched passwords locally', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const CampusConnectApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Student Name');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'student@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'different123');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  test('clearing auth data removes token and cached user', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'user_data': '{"name":"Student"}',
    });

    await AuthService().clearAuthData();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('auth_token'), null);
    expect(await AuthService().getCachedUser(), null);
  });

  test('login stores token and user for session restore', () async {
    SharedPreferences.setMockInitialValues({});
    final interceptor = InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path == '/auth/login') {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'data': {
                  'token': 'new-token',
                  'user': {'id': 3, 'name': 'Juan dela Cruz', 'role': 'student'},
                },
              },
            ),
          );
        } else {
          handler.next(options);
        }
      },
    );
    AuthService().dio.interceptors.add(interceptor);

    try {
      final user = await AuthService().login(
        'student@university.edu',
        'password123',
      );

      expect(user['name'], 'Juan dela Cruz');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('auth_token'), 'new-token');
      expect((await AuthService().getCachedUser())?['role'], 'student');
    } finally {
      AuthService().dio.interceptors.remove(interceptor);
    }
  });

  test('content models parse schedule and notification payloads', () {
    final schedule = ScheduleData.fromJson({
      'student': {'id': 3, 'name': 'Student'},
      'weekly_schedule': [
        {'day': 'Monday', 'classes': <Map<String, dynamic>>[]},
      ],
      'summary': {'total_subjects': 0, 'total_units': 0},
    });
    final notification = AppNotification.fromJson({
      'id': 8,
      'title': 'Welcome',
      'message': 'Welcome to CampusConnect.',
      'type': 'system',
      'is_read': false,
      'created_at': '2026-11-04T08:00:00Z',
    });

    expect(schedule.weeklySchedule.single.day, 'Monday');
    expect(notification.isRead, false);
    expect(notification.type, 'system');
  });
}
