import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ai_chat/presentation/screens/ai_chat_screen.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/students/presentation/providers/student_provider.dart';
import '../features/students/presentation/screens/student_detail_screen.dart';
import '../features/students/presentation/screens/student_form_screen.dart';
import '../features/students/presentation/screens/student_list_screen.dart';
import '../shared/widgets/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authStatus = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/students',
    redirect: (context, state) {
      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';
      if (authStatus == AuthStatus.unknown) {
        return null;
      }
      if (authStatus == AuthStatus.unauthenticated) {
        return isAuthRoute ? null : '/login';
      }
      if (authStatus == AuthStatus.authenticated && isAuthRoute) {
        return '/students';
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
