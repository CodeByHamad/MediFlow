import 'package:flutter/foundation.dart';

abstract final class Environment {
  static const name = String.fromEnvironment('APP_ENV', defaultValue: 'demo');
  static bool get emulator => name == 'emulator';
  static bool get remote => emulator || name == 'firebase';
  static const patientBackend = String.fromEnvironment(
    'PATIENT_BACKEND',
    defaultValue: 'functions',
  );
  static bool get firestorePatientBackend =>
      remote && patientBackend == 'firestore';
  static const sampleCatalog = bool.fromEnvironment('SAMPLE_CATALOG');
  static bool get storageAvailable => remote && !firestorePatientBackend;
  static const host = String.fromEnvironment(
    'EMULATOR_HOST',
    defaultValue: '127.0.0.1',
  );
  static String get label => emulator
      ? 'Firebase Emulator'
      : remote
      ? 'Connected'
      : 'Local demo';
  static bool get pushAvailable =>
      remote && !emulator && !kIsWeb && !firestorePatientBackend;
}
