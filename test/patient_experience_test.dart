import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mediflow/app/app.dart';
import 'package:mediflow/features/patient/data/demo_repository.dart';
import 'package:mediflow/features/patient/presentation/patient_controller.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
  });
  Future<GoRouter> launch(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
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
    return container.read(routerProvider);
  }

  testWidgets('Android zero-size startup recovers when surface is ready', (
    tester,
  ) async {
    await launch(tester, Size.zero);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpAndSettle();
    expect(find.text('Good care.\nMade simple.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(390, 844),
    const Size(320, 740),
    const Size(1440, 1000),
  ]) {
    testWidgets('dashboard and routes fit ${size.width}px', (tester) async {
      final router = await launch(tester, size);
      expect(find.text('Good care.\nMade simple.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final route in [
        '/explore',
        '/appointments',
        '/profile',
        '/doctor/d1',
        '/book/d1',
        '/appointment/demo-welcome',
        '/queue',
        '/notifications',
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: route);
      }
      router.go('/profile');
      await tester.pumpAndSettle();
      final darkSwitch = find.byType(Switch).first;
      await tester.ensureVisible(darkSwitch);
      await tester.tap(darkSwitch);
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(Switch).first)).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('doctor search narrows results and handles empty state', (
    tester,
  ) async {
    final router = await launch(tester, const Size(1000, 1000));
    router.go('/explore');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Sara');
    await tester.pumpAndSettle();
    expect(find.text('Dr. Sara Malik'), findsOneWidget);
    expect(find.text('Dr. Omar Ahmed'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'no matches');
    await tester.pumpAndSettle();
    expect(find.text('No specialists found'), findsOneWidget);
  });
  testWidgets('booking validates time and note then saves a visit', (
    tester,
  ) async {
    final router = await launch(tester, const Size(1000, 1200));
    router.go('/book/d2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a time to continue.'), findsOneWidget);
    await tester.tap(find.text('09:00 AM'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter at least 5 characters.'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField),
      'Routine demo consultation',
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm demo visit'));
    await tester.pumpAndSettle();
    expect(find.text('Your demo visit is saved'), findsOneWidget);
    expect(find.text('Routine demo consultation'), findsOneWidget);
    await tester.ensureVisible(find.text('Cancel demo visit'));
    await tester.tap(find.text('Cancel demo visit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel visit'));
    await tester.pumpAndSettle();
    expect(find.text('Demo visit cancelled'), findsWidgets);
  });
  testWidgets('queue simulation advances to the patients turn', (tester) async {
    final router = await launch(tester, const Size(1000, 1200));
    router.go('/queue');
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.ensureVisible(find.text('Simulate next patient'));
      await tester.tap(find.text('Simulate next patient'));
      await tester.pumpAndSettle();
    }
    expect(find.text('IT’S YOUR DEMO TURN'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
