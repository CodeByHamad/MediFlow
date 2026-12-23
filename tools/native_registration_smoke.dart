// Run only with APP_ENV=emulator on a connected Android device.
// Uses named Firebase apps so the user's default authentication session survives.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:mediflow/core/services/environment.dart';
import 'package:mediflow/core/services/firebase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: CircularProgressIndicator())),
    ),
  );
  if (!Environment.emulator) {
    throw StateError(
      'Native registration smoke test requires APP_ENV=emulator.',
    );
  }
  final suffix = DateTime.now().microsecondsSinceEpoch;
  final email = 'native-registration-smoke-$suffix@mediflow.test';
  const password = 'NativeEmulatorTest123!';
  String? uid;
  String status = 'FAIL';
  String? failure;
  FirebaseApp? goodApp;
  var stage = 'initialize';
  try {
    // Some plugin factories resolve the default app before selecting a named app.
    // Initialize it without signing in/out or changing its persisted session.
    await Firebase.initializeApp(options: FirebaseBootstrap.emulatorOptions);
    goodApp = await Firebase.initializeApp(
      name: 'registration-smoke-$suffix',
      options: FirebaseBootstrap.emulatorOptions,
    );
    final auth = FirebaseAuth.instanceFor(app: goodApp);
    final db = FirebaseFirestore.instanceFor(app: goodApp);
    final functions = FirebaseFunctions.instanceFor(app: goodApp);
    await auth.useAuthEmulator(
      Environment.host,
      9099,
      automaticHostMapping: false,
    );
    db.useFirestoreEmulator(
      Environment.host,
      8080,
      automaticHostMapping: false,
    );
    functions.useFunctionsEmulator(
      Environment.host,
      5001,
      automaticHostMapping: false,
    );
    stage = 'create account';
    final created = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    uid = created.user!.uid;
    await created.user!.updateDisplayName('Native Registration Smoke');

    stage = 'complete profile';
    await functions
        .httpsCallable('completePatientProfile')
        .call({'name': 'Native Registration Smoke'})
        .timeout(const Duration(seconds: 35));
    stage = 'read server profile';
    final profile = await db
        .doc('users/$uid')
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 15));
    if (!profile.exists ||
        profile.data()?['name'] != 'Native Registration Smoke' ||
        profile.data()?['role'] != 'patient' ||
        profile.data()?['active'] != true) {
      throw StateError(
        'Server-created patient profile did not match the registration.',
      );
    }
    stage = 'request verification';
    await created.user!.sendEmailVerification();
    await created.user!.reload();
    if (auth.currentUser!.emailVerified) {
      throw StateError('Registration must still require email verification.');
    }
    status = 'PASS';
  } catch (e) {
    failure = '$stage: $e';
  } finally {
    if (goodApp != null) {
      await FirebaseAuth.instanceFor(app: goodApp).signOut();
      await goodApp.delete();
    }
  }
  // No passwords, auth tokens, or verification links are printed.
  debugPrint(
    'MEDIFLOW_NATIVE_REGISTRATION_SMOKE ${jsonEncode({'status': status, 'uid': uid, 'error': ?failure})}',
  );
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              status == 'PASS'
                  ? 'Native registration check passed.\nVerified profile completion and email verification with the emulator configuration.'
                  : 'Native registration check failed.\n$failure',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ),
  );
}
