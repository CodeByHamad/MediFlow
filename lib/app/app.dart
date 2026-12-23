import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/repository_gate.dart';
import '../features/authentication/domain/app_session.dart';
import '../features/authentication/presentation/auth_controller.dart';
import '../features/authentication/presentation/auth_screens.dart';
import '../features/authentication/presentation/onboarding_screen.dart';
import '../features/authentication/presentation/role_selection_screen.dart';
import '../features/hospital_admin/presentation/staff_shell.dart';
import '../features/hospital_admin/presentation/dashboard_screen.dart';
import '../features/hospital_admin/presentation/hospital_dashboard.dart';
import '../features/hospital_admin/presentation/management_screens.dart';
import '../features/doctor/presentation/schedule_screen.dart';
import '../features/queue_management/presentation/staff_queue_screen.dart';
import '../features/appointments/presentation/check_in_screen.dart';
import '../features/appointments/presentation/staff_appointments_screen.dart';
import '../features/appointments/presentation/reschedule_screen.dart';
import '../features/appointments/presentation/walk_in_screen.dart';

import '../features/patient/presentation/patient_controller.dart';
import '../features/patient/presentation/home_screen.dart';
import '../features/patient/presentation/explore_screen.dart';
import '../features/patient/presentation/doctor_screen.dart';
import '../features/patient/presentation/hospital_screen.dart';
import '../features/appointments/presentation/booking_screen.dart';
import '../features/appointments/presentation/appointments_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/queue_management/presentation/queue_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import 'shell.dart';
import 'theme/app_theme.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, next) => refresh.value++);
  final router = GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) =>
        sessionRedirect(ref.read(sessionProvider), state.uri.path),
    routes: [
      GoRoute(
        path: '/loading',
        builder: (_, s) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/welcome', builder: (_, s) => const RoleSelectionScreen()),
      GoRoute(path: '/intro', builder: (_, s) => const OnboardingScreen()),
      GoRoute(
        path: '/login',
        builder: (_, s) =>
            AuthScreen(role: s.uri.queryParameters['role'] ?? 'patient'),
      ),
      GoRoute(
        path: '/register',
        builder: (_, s) => AuthScreen(
          mode: 'register',
          role: s.uri.queryParameters['role'] ?? 'patient',
        ),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, s) => AuthScreen(
          mode: 'reset',
          role: s.uri.queryParameters['role'] ?? 'patient',
        ),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (_, s) => const SessionGateScreen(mode: 'verify'),
      ),
      GoRoute(
        path: '/complete-profile',
        builder: (_, s) => const SessionGateScreen(mode: 'complete'),
      ),
      GoRoute(
        path: '/account-unavailable',
        builder: (_, s) => const SessionGateScreen(mode: 'blocked'),
      ),
      GoRoute(
        path: '/session-error',
        builder: (_, s) => const SessionGateScreen(mode: 'error'),
      ),
      ShellRoute(
        builder: (context, state, child) {
          final session = ref.read(sessionProvider).asData?.value;
          return session != null && session.role != UserRole.patient
              ? StaffShell(
                  path: state.uri.path,
                  child: RepositoryGate(child: child),
                )
              : AppShell(
                  path: state.uri.path,
                  child: RepositoryGate(child: child),
                );
        },
        routes: [
          GoRoute(
            path: '/staff',
            builder: (_, s) => const StaffDashboardScreen(),
          ),
          GoRoute(
            path: '/staff/more',
            builder: (_, s) => const HospitalMoreScreen(),
          ),
          GoRoute(
            path: '/staff/walk-in',
            builder: (_, s) => const WalkInScreen(),
          ),
          GoRoute(
            path: '/staff/analytics',
            builder: (_, s) => const StaffDashboardScreen(analytics: true),
          ),
          GoRoute(
            path: '/staff/doctors',
            builder: (_, s) => const DoctorManagementScreen(),
          ),
          GoRoute(
            path: '/staff/departments',
            builder: (_, s) => const DepartmentManagementScreen(),
          ),
          GoRoute(
            path: '/staff/hospital',
            builder: (_, s) => const HospitalManagementScreen(),
          ),
          GoRoute(
            path: '/staff/schedule',
            builder: (_, s) =>
                ScheduleScreen(doctorId: s.uri.queryParameters['doctor']),
          ),
          GoRoute(
            path: '/staff/queue',
            builder: (_, s) => const StaffQueueScreen(),
          ),
          GoRoute(
            path: '/staff/check-in',
            builder: (_, s) => const CheckInScreen(),
          ),
          GoRoute(
            path: '/staff/appointments',
            builder: (_, s) => const StaffAppointmentsScreen(),
          ),
          GoRoute(
            path: '/reschedule/:id',
            builder: (_, s) => RescheduleScreen(id: s.pathParameters['id']!),
          ),
          GoRoute(path: '/', builder: (_, state) => const HomeScreen()),
          GoRoute(
            path: '/hospital/:id',
            builder: (_, s) => HospitalScreen(id: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/explore',
            builder: (_, state) => ExploreScreen(
              specialty: state.uri.queryParameters['specialty'],
              query: state.uri.queryParameters['q'],
              hospitalId: state.uri.queryParameters['hospital'],
              tab: state.uri.queryParameters['tab'],
            ),
          ),
          GoRoute(
            path: '/doctor/:id',
            builder: (_, state) =>
                DoctorScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/book/:id',
            builder: (_, state) =>
                BookingScreen(doctorId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/appointments',
            builder: (_, state) => const AppointmentsScreen(),
          ),
          GoRoute(
            path: '/appointment/:id',
            builder: (_, state) =>
                AppointmentDetailScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, state) => const ProfileScreen(),
          ),
          GoRoute(path: '/queue', builder: (_, state) => const QueueScreen()),
          GoRoute(
            path: '/notifications',
            builder: (_, state) => const NotificationsScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/'),
          child: const Text('Page not found. Return home'),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  ref.onDispose(refresh.dispose);
  return router;
});

String? sessionRedirect(AsyncValue<AppSession?> value, String path) {
  if (value.isLoading) {
    return path == '/loading' ? null : '/loading';
  }
  if (value.hasError) {
    return path == '/session-error' ? null : '/session-error';
  }
  final session = value.asData?.value;
  const public = [
    '/welcome',
    '/intro',
    '/login',
    '/register',
    '/reset-password',
  ];
  if (session == null) {
    return public.contains(path) ? null : '/welcome';
  }
  if (!session.profileComplete && session.role == UserRole.patient) {
    return path == '/complete-profile' ? null : '/complete-profile';
  }
  if (session.needsVerification) {
    return path == '/verify-email' ? null : '/verify-email';
  }
  if (!session.active ||
      (session.role != UserRole.patient && session.hospitalId == null) ||
      (session.role == UserRole.doctor && session.doctorId == null)) {
    return path == '/account-unavailable' ? null : '/account-unavailable';
  }
  if (public.contains(path) ||
      [
        '/loading',
        '/verify-email',
        '/complete-profile',
        '/session-error',
        '/account-unavailable',
      ].contains(path)) {
    return session.home;
  }
  if (session.role == UserRole.patient && path.startsWith('/staff')) {
    return '/';
  }
  if (session.role != UserRole.patient &&
      !path.startsWith('/staff') &&
      !['/profile', '/notifications'].contains(path) &&
      !path.startsWith('/reschedule/')) {
    return '/staff';
  }
  if (session.role == UserRole.doctor &&
      [
        '/staff/doctors',
        '/staff/more',
        '/staff/departments',
        '/staff/hospital',
        '/staff/check-in',
        '/staff/analytics',
        '/staff/walk-in',
      ].contains(path)) {
    return '/staff';
  }
  return null;
}

class MediFlowApp extends ConsumerWidget {
  const MediFlowApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(darkModeProvider);
    return MaterialApp.router(
      title: 'MediFlow · Your health, in good hands',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
