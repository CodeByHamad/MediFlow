import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/environment.dart';
import '../../../core/services/latest_stream.dart';
import '../../../core/services/firebase_bootstrap.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/spark_patient_service.dart';
import '../../../core/services/spark_registration_service.dart';

import '../domain/app_session.dart';

class AuthRevision extends Notifier<int> {
  @override
  int build() => 0;
  void refresh() => state++;
}

final authRevisionProvider = NotifierProvider<AuthRevision, int>(
  AuthRevision.new,
);
final registrationHospitalsProvider =
    StreamProvider<QuerySnapshot<Map<String, dynamic>>>(
      (ref) => Environment.remote
          ? FirebaseFirestore.instance
                .collection('hospitals')
                .where('isPublished', isEqualTo: true)
                .snapshots()
          : const Stream.empty(),
    );
final sessionProvider = StreamProvider<AppSession?>((ref) {
  ref.watch(authRevisionProvider);
  if (!Environment.remote) {
    return Stream.value(const AppSession.demo());
  }
  if (FirebaseBootstrap.error != null) {
    return Stream.error(StateError(FirebaseBootstrap.error!));
  }
  return latestStream(
    FirebaseAuth.instance.authStateChanges().map((user) async* {
      if (user == null) {
        yield null;
        return;
      }
      if (Environment.firestorePatientBackend) {
        // Spark roles live in protected profiles, so no forced token/claim
        // refresh or sequential server fetch is required before showing the UI.
        Future<Object?> validateAccount() async {
          try {
            await user.reload().timeout(const Duration(seconds: 8));
            return null;
          } on TimeoutException {
            return null; // Previously loaded profiles remain available offline.
          } on FirebaseAuthException catch (error) {
            return error.code == 'network-request-failed' ? null : error;
          } catch (error) {
            return error;
          }
        }

        // Validate disabled/deleted accounts concurrently with profile loading.
        // Capture failures as values until a profile arrives to avoid unhandled
        // asynchronous errors when the device has no cached profile yet.
        final validation = validateAccount();
        final profiles = FirebaseFirestore.instance
            .doc('users/${user.uid}')
            .snapshots(includeMetadataChanges: true)
            .where((profile) => profile.exists || !profile.metadata.isFromCache)
            .asyncMap((profile) async {
              final failure = await validation;
              if (failure != null) throw failure;
              return AppSession.fromAccount(
                uid: user.uid,
                email: user.email ?? '',
                displayName: user.displayName,
                verified: user.emailVerified,
                profileRoles: true,
                profile: profile.data(),
              );
            });
        yield* initialDataTimeout(profiles, const Duration(seconds: 10));
        return;
      }
      bool offline = false;
      try {
        await user.reload().timeout(const Duration(seconds: 8));
      } on TimeoutException {
        offline = true;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'network-request-failed') {
          offline = true;
        } else {
          rethrow;
        }
      }
      final current = FirebaseAuth.instance.currentUser;
      if (current == null || current.uid != user.uid) {
        return;
      }
      final token = await current
          .getIdTokenResult(!offline)
          .timeout(const Duration(seconds: 8));
      final profileRef = FirebaseFirestore.instance.doc('users/${current.uid}');
      DocumentSnapshot<Map<String, dynamic>> profile;
      try {
        profile = await profileRef
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 8));
      } on TimeoutException {
        profile = await profileRef.get(const GetOptions(source: Source.cache));
      } on FirebaseException catch (e) {
        if (['unavailable', 'deadline-exceeded'].contains(e.code)) {
          profile = await profileRef.get(
            const GetOptions(source: Source.cache),
          );
        } else {
          rethrow;
        }
      }
      AppSession fromProfile(DocumentSnapshot<Map<String, dynamic>> profile) {
        return AppSession.fromAccount(
          uid: current.uid,
          email: current.email ?? '',
          displayName: current.displayName,
          verified: current.emailVerified,
          profileRoles: false,
          profile: profile.data(),
          claims: token.claims,
        );
      }

      yield fromProfile(profile);
      yield* profileRef.snapshots().map(fromProfile);
    }),
  ).distinct((before, after) => before?.accessKey == after?.accessKey);
});

class AuthService {
  static Future<void> signIn(String email, String password) => FirebaseAuth
      .instance
      .signInWithEmailAndPassword(email: email.trim(), password: password);
  static Future<void> register(
    String name,
    String email,
    String password, {
    UserRole role = UserRole.patient,
    String hospitalName = '',
    String area = '',
    String? hospitalId,
  }) async {
    // A secondary Auth instance keeps signup from signing the patient into the
    // main app. The registration screen stays mounted until setup is complete.
    final app = await Firebase.initializeApp(
      name: 'patient-registration-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    final db = FirebaseFirestore.instanceFor(app: app);
    final functions = FirebaseFunctions.instanceFor(app: app);
    try {
      if (Environment.emulator) {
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
      }
      UserCredential result;
      try {
        result = await auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
      } on FirebaseAuthException catch (error) {
        if (!Environment.firestorePatientBackend ||
            error.code != 'email-already-in-use') {
          rethrow;
        }
        // Resume interrupted signup only after proving account ownership.
        result = await auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final existing = await db
            .doc('users/${result.user!.uid}')
            .get(const GetOptions(source: Source.server));
        if (existing.exists) rethrow;
      }
      await result.user!.updateDisplayName(name.trim());
      if (Environment.firestorePatientBackend) {
        await SparkRegistrationService(db, auth).create(
          role: role,
          name: name,
          hospitalName: hospitalName,
          area: area,
          hospitalId: hospitalId,
        );
      } else {
        await functions.httpsCallable('completePatientProfile').call({
          'name': name.trim(),
        });
        await result.user!.sendEmailVerification();
      }
    } finally {
      try {
        await auth.signOut();
      } finally {
        await app.delete();
      }
    }
  }

  static Future<void> completeProfile(String name) async {
    if (Environment.firestorePatientBackend) {
      await SparkPatientService().completeProfile(name);
    } else {
      await FirebaseFunctions.instance
          .httpsCallable('completePatientProfile')
          .call({'name': name.trim()});
    }
    final user = FirebaseAuth.instance.currentUser;
    if (!Environment.firestorePatientBackend &&
        user != null &&
        !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  static Future<void> reset(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }

  static Future<void> verify() =>
      FirebaseAuth.instance.currentUser!.sendEmailVerification();
  static Future<void> signOut() async {
    try {
      await NotificationService.unregister().timeout(
        const Duration(seconds: 3),
      );
    } catch (_) {
      /* Sign-out must still revoke the local session when offline. */
    }
    await FirebaseAuth.instance.signOut();
  }
}

String friendlyError(Object error) {
  if (error is TimeoutException) {
    return 'The connection is taking too long. Check your internet connection and retry.';
  }
  if (error is FirebaseFunctionsException) {
    return error.message ?? 'The server could not complete this action.';
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'Email or password is incorrect.',
      'email-already-in-use' =>
        'This email already has an account. Sign in or reset your password.',
      'weak-password' => 'Use a stronger password with at least 8 characters.',
      'network-request-failed' =>
        'Could not connect. Check your internet connection and try again.',
      'too-many-requests' => 'Too many attempts. Please wait and try again.',
      'user-disabled' =>
        'This account has been disabled. Contact your hospital administrator.',
      'invalid-email' => 'Enter a valid email address.',
      'requires-recent-login' =>
        'Sign in again before changing account security settings.',
      _ => error.message ?? 'Authentication failed. Please try again.',
    };
  }
  if (error is FirebaseException) {
    if (error.plugin == 'mediflow') return error.message ?? 'Please try again.';
    return switch (error.code) {
      'permission-denied' =>
        'This action is not allowed for your account. Sign in again and retry.',
      'unavailable' || 'deadline-exceeded' => 'Could not reach the server. Check your internet connection and try again.',
      'aborted' => 'Availability changed while saving. Refresh and try again.',
      _ => 'Could not save this change. Refresh and try again.',
    };
  }
  return 'Could not complete this action. Check your connection and try again.';
}
