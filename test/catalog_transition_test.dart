import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediflow/app/app.dart';
import 'package:mediflow/features/authentication/domain/app_session.dart';
import 'package:mediflow/features/authentication/presentation/auth_controller.dart';
import 'package:mediflow/features/hospital_admin/presentation/workspace_providers.dart';
import 'package:mediflow/features/patient/domain/models.dart';
import 'package:mediflow/features/patient/domain/patient_repository.dart';
import 'package:mediflow/features/patient/presentation/patient_controller.dart';

class CatalogFixture extends PatientRepository with ChangeNotifier {
  PatientProfile currentProfile = const PatientProfile(name: 'Registered user');
  @override
  List<Doctor> doctors = [];
  @override
  List<Hospital> hospitals = [];
  @override
  List<Appointment> appointments = [];
  @override
  PatientProfile get profile => currentProfile;
  @override
  bool get storageRecovered => false;
  @override
  Future<void> book(Appointment appointment) async =>
      throw UnsupportedError('Read-only fixture');
  @override
  Future<void> cancel(String id) async =>
      throw UnsupportedError('Read-only fixture');
  @override
  Future<void> updateProfile(PatientProfile profile) async =>
      throw UnsupportedError('Read-only fixture');
  @override
  Future<void> reschedule(
    String id,
    DateTime date,
    String slot, {
    String? slotId,
  }) async => throw UnsupportedError('Read-only fixture');
}

const doctor = Doctor(
  id: 'registered-doctor',
  name: 'Registered clinician',
  specialty: 'Family medicine',
  hospitalId: 'registered-hospital',
  hospital: 'Registered clinic',
  fee: 2500,
  rating: 0,
  experience: 4,
  image: '',
  color: 0xFFE4F0EB,
  bio: 'Public profile supplied by the hospital.',
);

void main() {
  test('catalog and appointment updates do not trigger theme changes', () {
    final repository = CatalogFixture();
    final container = ProviderContainer(
      overrides: [patientRepositoryProvider.overrideWithValue(repository)],
    );
    final changes = <bool>[];
    final subscription = container.listen(
      darkModeProvider,
      (previous, next) => changes.add(next),
      fireImmediately: true,
    );
    repository.notifyListeners();
    expect(container.read(darkModeProvider), isFalse);
    expect(changes, [false]);
    repository.currentProfile = repository.currentProfile.copyWith(
      darkMode: true,
    );
    repository.notifyListeners();
    expect(container.read(darkModeProvider), isTrue);
    expect(changes, [false, true]);
    subscription.close();
    container.dispose();
    repository.dispose();
  });
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
  });
  Future<ProviderContainer> launch(
    WidgetTester tester,
    CatalogFixture repository, {
    UserRole role = UserRole.patient,
    double width = 360,
    List<CloudRecord> schedules = const [],
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 820);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
        patientRepositoryProvider.overrideWithValue(repository),
        sessionProvider.overrideWith(
          (ref) => Stream.value(
            AppSession(
              uid: 'registered',
              email: 'registered@example.test',
              name: 'Registered user',
              role: role,
              verified: false,
              verificationRequired: false,
              active: true,
              hospitalId: role == UserRole.patient
                  ? null
                  : 'registered-hospital',
            ),
          ),
        ),
        workspaceProvider.overrideWith(
          (ref, name) => Stream.value(
            name == 'doctor_schedules' ? schedules : <CloudRecord>[],
          ),
        ),
        hospitalDetailsProvider.overrideWith((ref, id) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MediFlowApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  for (final width in [320.0, 1440.0]) {
    for (final count in [0, 1]) {
      testWidgets('patient screens handle $count doctors at $width px', (
        tester,
      ) async {
        final repository = CatalogFixture();
        if (count == 1) {
          repository.doctors = [doctor];
          repository.hospitals = [
            const Hospital(
              'registered-hospital',
              'Registered clinic',
              'Karachi',
              'Clinic information',
              ['Family medicine'],
            ),
          ];
        }
        final container = await launch(tester, repository, width: width);
        final router = container.read(routerProvider);
        for (final path in [
          '/',
          '/explore',
          '/explore?tab=hospitals',
          '/appointments',
        ]) {
          router.go(path);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: path);
        }
      });
    }
  }

  testWidgets('appointment history survives a removed public doctor profile', (
    tester,
  ) async {
    final repository = CatalogFixture()
      ..appointments = [
        Appointment(
          id: 'historical',
          doctorId: 'removed',
          doctorName: 'Previous clinician',
          date: DateTime.now().add(const Duration(days: 1)),
          slot: '10:00 AM',
          reason: 'Previously booked consultation',
          hospitalId: 'removed-hospital',
          fee: 2500,
        ),
      ];
    final container = await launch(tester, repository);
    final router = container.read(routerProvider);
    for (final path in ['/', '/appointments', '/appointment/historical']) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
    }
    expect(find.text('Previous clinician'), findsOneWidget);
    expect(repository.doctorFor(repository.appointments.first).active, isFalse);
  });

  testWidgets('newly added doctors appear without reopening Explore', (
    tester,
  ) async {
    final repository = CatalogFixture();
    final container = await launch(tester, repository);
    container.read(routerProvider).go('/explore');
    await tester.pumpAndSettle();
    expect(find.text('Registered clinician'), findsNothing);
    repository.doctors = [doctor];
    repository.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('Registered clinician'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new hospital can open empty staff workspaces', (tester) async {
    final container = await launch(
      tester,
      CatalogFixture(),
      role: UserRole.admin,
    );
    final router = container.read(routerProvider);
    for (final path in [
      '/staff',
      '/staff/doctors',
      '/staff/departments',
      '/staff/appointments',
      '/staff/schedule',
      '/staff/queue',
      '/staff/walk-in',
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
    }
  });

  testWidgets('switching doctors does not copy another doctors schedule', (
    tester,
  ) async {
    final repository = CatalogFixture()
      ..doctors = [
        doctor,
        const Doctor(
          id: 'second-doctor',
          name: 'Second clinician',
          specialty: 'General',
          hospitalId: 'registered-hospital',
          hospital: 'Registered clinic',
          fee: 2000,
          rating: 0,
          experience: 2,
          image: '',
          color: 0xFFE4F0EB,
          bio: 'Hospital supplied profile.',
        ),
      ];
    final container = await launch(
      tester,
      repository,
      role: UserRole.admin,
      schedules: [
        const CloudRecord('registered-doctor', {
          'days': [1],
          'leaveDates': ['2027-01-01'],
          'startMinute': 480,
          'endMinute': 600,
          'duration': 15,
          'breakStart': 540,
          'breakEnd': 540,
        }),
      ],
    );
    final router = container.read(routerProvider);
    router.go('/staff/schedule?doctor=registered-doctor');
    await tester.pumpAndSettle();
    final duration = find.byWidgetPredicate(
      (widget) => widget is DropdownButtonFormField<int>,
    );
    expect(
      tester.widget<DropdownButtonFormField<int>>(duration).initialValue,
      15,
    );
    expect(find.text('2027-01-01'), findsOneWidget);
    router.go('/staff/schedule?doctor=second-doctor');
    await tester.pumpAndSettle();
    expect(
      tester.widget<DropdownButtonFormField<int>>(duration).initialValue,
      30,
    );
    expect(find.text('2027-01-01'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
