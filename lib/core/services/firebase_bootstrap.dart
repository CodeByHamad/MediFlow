import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'environment.dart';

/// Initializes either the isolated emulator project or explicitly configured Firebase.
abstract final class FirebaseBootstrap {
  // Firebase Core uses this valid-format, non-production key for demo projects.
  // Android Functions also initializes Installations, which validates its format.
  // Retain the app ID/bucket so existing emulator sessions and uploads are preserved.
  static const emulatorOptions = FirebaseOptions(
    apiKey: 'ADemoProjectApiKey000000000000000000000',
    appId: '1:1234567890:android:mediflow',
    messagingSenderId: '1234567890',
    projectId: 'demo-mediflow',
    storageBucket: 'demo-mediflow.appspot.com',
  );
  static bool get configured => Environment.remote;
  static String? error;
  static Future<void> initialize() async {
    error = null;
    if (!configured) {
      return;
    }
    try {
      if (Environment.emulator) {
        await Firebase.initializeApp(options: emulatorOptions);
        await FirebaseAuth.instance.useAuthEmulator(
          Environment.host,
          9099,
          automaticHostMapping: false,
        );
        FirebaseFirestore.instance.useFirestoreEmulator(
          Environment.host,
          8080,
          automaticHostMapping: false,
        );
        FirebaseFunctions.instance.useFunctionsEmulator(
          Environment.host,
          5001,
          automaticHostMapping: false,
        );
        await FirebaseStorage.instance.useStorageEmulator(
          Environment.host,
          9199,
          automaticHostMapping: false,
        );
        return;
      }
      const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
      const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
      const appId = String.fromEnvironment('FIREBASE_APP_ID');
      const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
      if ([apiKey, projectId, appId, senderId].any((v) => v.isEmpty)) {
        throw StateError('Missing Firebase configuration.');
      }
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: senderId,
          projectId: projectId,
          storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
          authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
        ),
      );
    } catch (_) {
      error = 'Firebase could not initialize. Check the selected environment and configuration.';
    }
  }
}
