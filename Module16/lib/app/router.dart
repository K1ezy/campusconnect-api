import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ai_chat/presentation/screens/ai_chat_screen.dart';
import '../features/announcements/presentation/providers/announcement_provider.dart';
import '../features/announcements/presentation/screens/announcement_form_screen.dart';
import '../features/announcements/presentation/screens/announcements_screen.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/events/presentation/providers/event_provider.dart';
import '../features/events/presentation/screens/event_form_screen.dart';
import '../features/events/presentation/screens/events_screen.dart';
import '../features/home/home_screen.dart';
import '../features/students/presentation/providers/student_provider.dart';
import '../features/students/presentation/screens/student_detail_screen.dart';
import '../features/students/presentation/screens/student_form_screen.dart';
import '../features/students/presentation/screens/student_list_screen.dart';
import '../shared/widgets/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authStatus = ref.watch(authStateProvider);
  final user = ref.watch(currentUserProvider);

  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final isAuthRoute = loc == '/login' || loc == '/register';
      if (authStatus == AuthStatus.unknown) {
        return null;
      }
      if (authStatus == AuthStatus.unauthenticated) {
        return isAuthRoute ? null : '/login';
      }
      if (authStatus == AuthStatus.authenticated && isAuthRoute) {
        return '/home';
      }
      // Route-level role guards
      if (loc.startsWith('/announcements/') &&
          !(user?.canManageAnnouncements ?? false)) {
        return '/announcements';
      }
      if (loc.startsWith('/events/') && !(user?.canManageEvents ?? false)) {
        return '/events';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          if (authStatus == AuthStatus.unknown) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return AppShell(location: state.matchedLocation, child: child);
        },
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, __) => const HomeScreen(),
          ),
          GoRoute(
            path: '/announcements',
            builder: (_, __) => const AnnouncementsScreen(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, __) => const AnnouncementFormScreen(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (ctx, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  final items = ProviderScope.containerOf(ctx)
                      .read(announcementListProvider)
                      .items;
                  final match = items.where((a) => a.id == id);
                  if (match.isEmpty) return const AnnouncementsScreen();
                  return AnnouncementFormScreen(announcement: match.first);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/events',
            builder: (_, __) => const EventsScreen(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, __) => const EventFormScreen(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (ctx, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  final items = ProviderScope.containerOf(ctx)
                      .read(eventListProvider)
                      .items;
                  final match = items.where((e) => e.id == id);
                  if (match.isEmpty) return const EventsScreen();
                  return EventFormScreen(event: match.first);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/students',
            builder: (_, __) => const StudentListScreen(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, __) => const StudentFormScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (ctx, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  return StudentDetailScreen(studentId: id);
                },
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (ctx, state) {
                      final id = int.parse(state.pathParameters['id']!);
                      final students = ProviderScope.containerOf(ctx)
                          .read(studentListProvider)
                          .students;
                      final match = students.where((s) => s.id == id);
                      if (match.isEmpty) {
                        return const StudentListScreen();
                      }
                      return StudentFormScreen(student: match.first);
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/assistant',
            builder: (_, __) => const AiChatScreen(),
          ),
        ],
      ),
    ],
  );
});
