import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediflow/app/app.dart';
import 'package:mediflow/features/authentication/domain/app_session.dart';
import 'package:mediflow/features/authentication/presentation/auth_controller.dart';
import 'package:mediflow/features/hospital_admin/presentation/workspace_providers.dart';
import 'package:mediflow/features/patient/data/demo_repository.dart';
import 'package:mediflow/features/patient/presentation/patient_controller.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
  });
  for (final role in [UserRole.doctor, UserRole.admin]) {
    for (final size in [const Size(360, 800), const Size(1440, 1000)]) {
      testWidgets('${role.name} workspace fits ${size.width}px', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final container = ProviderContainer(
          overrides: [
            sessionProvider.overrideWith(
              (ref) => Stream.value(
                AppSession(
                  uid: 'test',
                  email: 'staff@mediflow.test',
                  name: 'Dr. Test Account',
                  role: role,
                  verified: true,
                  active: true,
                  hospitalId: 'h1',
                  doctorId: role == UserRole.doctor ? 'd1' : null,
                ),
              ),
            ),
            patientRepositoryProvider.overrideWithValue(
              DemoRepository.memory(),
            ),
            workspaceProvider.overrideWith(
              (ref, name) => Stream.value(<CloudRecord>[]),
            ),
            hospitalDetailsProvider.overrideWith(
              (ref, id) => Stream.value(
                const CloudRecord('h1', {
                  'name': 'Evergreen Medical Center',
                  'area': 'Karachi',
                  'description': 'Fictional hospital for testing.',
                  'phone': '+92 21 5550 0100',
                  'hours': '9 AM–4 PM',
                  'facilities': ['Parking'],
                }),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MediFlowApp(),
          ),
        );
        await tester.pumpAndSettle();
        final router = container.read(routerProvider);
        for (final path in [
          '/staff',
          '/staff/appointments',
          '/staff/queue',
          '/staff/schedule',
          if (role == UserRole.admin) ...[
            '/staff/doctors',
            '/staff/departments',
            '/staff/hospital',
            '/staff/analytics',
            '/staff/more',
            '/staff/check-in',
          ],
          '/profile',
        ]) {
          router.go(path);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: path);
        }
      });
    }
  }
  testWidgets('onboarding and authentication screens fit a compact phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith((ref) => Stream.value(null)),
        patientRepositoryProvider.overrideWithValue(DemoRepository.memory()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MediFlowApp(),
      ),
    );
    await tester.pumpAndSettle();
    final router = container.read(routerProvider);
    router.go('/welcome');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('I represent a hospital'));
    await tester.tap(find.text('I represent a hospital'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create an account'));
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['role'],
      'hospital',
    );
    expect(find.text('Hospital name'), findsOneWidget);
    for (final route in [
      '/welcome',
      '/login',
      '/register',
      '/register?role=hospital',
      '/login?role=hospital',
      '/register?role=doctor',
      '/reset-password',
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
    }
    router.go('/register');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create patient account'));
    await tester.tap(find.text('Create patient account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
  });
}
