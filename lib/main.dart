import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/services/firebase_bootstrap.dart';
import 'core/services/environment.dart';
import 'features/patient/data/demo_repository.dart';
import 'features/patient/presentation/patient_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.initialize();
  final repository = Environment.remote
      ? DemoRepository.memory()
      : await DemoRepository.load();
  runApp(
    ProviderScope(
      overrides: [demoRepositoryProvider.overrideWithValue(repository)],
      child: const MediFlowApp(),
    ),
  );
}
