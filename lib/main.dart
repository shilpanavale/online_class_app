// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/home_screen.dart';
import 'screens/teacher_live_screen.dart';
import 'screens/student_watch_screen.dart';

void main() {
  runApp(const ProviderScope(child: OnlineClassApp()));
}

final _router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => const HomeScreen(),
    ),
    GoRoute(
      path: '/teacher',
      builder: (context, state) {
        final extra = state.extra as Map<String, String>;
        return TeacherLiveScreen(
          roomName:    extra['roomName']!,
          teacherName: extra['teacherName']!,
        );
      },
    ),
    GoRoute(
      path: '/student',
      builder: (context, state) {
        final extra = state.extra as Map<String, String>;
        return StudentWatchScreen(
          roomName:    extra['roomName']!,
          studentName: extra['studentName']!,
        );
      },
    ),
  ],
);

class OnlineClassApp extends StatelessWidget {
  const OnlineClassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Online Class',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0F0F1A),
      ),
      routerConfig: _router,
    );
  }
}
