// Real Firebase regression check using one clearly named disposable QA account.
// It never requests or consumes verification links for the user's account.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mediflow/core/services/environment.dart';
import 'package:mediflow/core/services/firebase_bootstrap.dart';
import 'package:mediflow/core/services/spark_patient_service.dart';
import 'package:mediflow/features/authentication/presentation/auth_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: CircularProgressIndicator())),
    ),
  );
  if (Environment.name != 'firebase' ||
      !Environment.firestorePatientBackend ||
      const String.fromEnvironment('FIREBASE_PROJECT_ID') !=
          'mediflow-care-20261220') {
    throw StateError(
      'This check requires the dedicated MediFlow cloud Spark configuration.',
    );
  }
  final suffix = DateTime.now().microsecondsSinceEpoch;
  FirebaseApp? app;
  String? uid, failure;
  var stage = 'initialize', status = 'FAIL';
  try {
    await FirebaseBootstrap.initialize();
    if (FirebaseBootstrap.error != null) {
      throw StateError(FirebaseBootstrap.error!);
    }
    final originalUid = FirebaseAuth.instance.currentUser?.uid;
    final email = 'mediflow-native-qa-$suffix@example.invalid';
    final password = 'MediFlowQA${suffix}Aa!';
    stage = 'register without signing into the main app';
    await AuthService.register('MediFlow Native Cloud QA', email, password);
    if (FirebaseAuth.instance.currentUser?.uid != originalUid) {
      throw StateError('Registration changed the main login session.');
    }
    app = await Firebase.initializeApp(
      name: 'mediflow-cloud-qa-$suffix',
      options: Firebase.app().options,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    final db = FirebaseFirestore.instanceFor(app: app);
    final service = SparkPatientService(firestore: db, auth: auth);
    stage = 'login with the registered account';
    final created = await auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    uid = created.user!.uid;
    if (created.user!.emailVerified) {
      throw StateError(
        'The test must use an account without email verification.',
      );
    }
    stage = 'read the registered profile';
    await service.completeProfile('MediFlow Native Cloud QA');
    final tomorrow = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5, days: 1))
        .toIso8601String()
        .substring(0, 10);
    await auth.currentUser!.getIdToken(true);
    stage = 'load cloud catalog and slots';
    final catalog = await db
        .collection('doctors')
        .where('isPublished', isEqualTo: true)
        .get(const GetOptions(source: Source.server));
    if (catalog.docs.length < 2) throw StateError('Doctor catalog is empty.');
    final slots = await db
        .collection('time_slots')
        .where('doctorId', isEqualTo: 'd1')
        .where('date', isEqualTo: tomorrow)
        .get(const GetOptions(source: Source.server));
    final free = slots.docs
        .where(
          (s) => s.data()['bookedBy'] == null && s.data()['blocked'] == false,
        )
        .toList();
    if (free.length < 2) throw StateError('Not enough test slots.');
    final id = 'qa_cloud_$suffix';
    stage = 'book';
    await service.book(
      requestId: id,
      slotId: free[0].id,
      reason: 'Disposable cloud QA visit',
    );
    await service.book(
      requestId: id,
      slotId: free[0].id,
      reason: 'Disposable cloud QA visit',
    );
    if ((await db
                .doc('appointments/$id')
                .get(const GetOptions(source: Source.server)))
            .data()?['status'] !=
        'confirmed') {
      throw StateError('Booking was not confirmed.');
    }
    stage = 'reschedule';
    await service.change(id, newSlotId: free[1].id);
    if ((await free[0].reference.get(const GetOptions(source: Source.server)))
            .data()?['bookedBy'] !=
        null) {
      throw StateError('Old slot was not released.');
    }
    if ((await free[1].reference.get(const GetOptions(source: Source.server)))
            .data()?['bookedBy'] !=
        id) {
      throw StateError('New slot was not reserved.');
    }
    stage = 'cancel';
    await service.change(id);
    if ((await db
                .doc('appointments/$id')
                .get(const GetOptions(source: Source.server)))
            .data()?['status'] !=
        'cancelled') {
      throw StateError('Cancellation was not saved.');
    }
    if ((await free[1].reference.get(const GetOptions(source: Source.server)))
            .data()?['bookedBy'] !=
        null) {
      throw StateError('Cancelled slot was not released.');
    }
    stage = 'profile preferences and notifications';
    await db.doc('users/$uid').update({
      'phone': '+92 300 1234567',
      'darkMode': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final notifications = await db
        .collection('notifications')
        .where('ownerId', isEqualTo: uid)
        .get(const GetOptions(source: Source.server));
    if (notifications.size != 3) {
      throw StateError(
        'Expected booking, reschedule and cancellation notifications.',
      );
    }
    await notifications.docs.first.reference.update({'read': true});
    if (auth.currentUser!.emailVerified ||
        FirebaseAuth.instance.currentUser?.uid != originalUid) {
      throw StateError(
        'Patient access must not alter email verification or the main session.',
      );
    }
    status = 'PASS';
  } catch (e) {
    failure = '$stage: $e';
  } finally {
    if (app != null) {
      await FirebaseAuth.instanceFor(app: app).signOut();
      await app.delete();
    }
  }
  debugPrint(
    'MEDIFLOW_CLOUD_PATIENT_SMOKE ${jsonEncode({'status': status, 'uid': uid, 'error': ?failure})}',
  );
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              status == 'PASS'
                  ? 'Cloud patient backend check passed.\nRegister, return to login, sign in, book, reschedule and cancel without requiring email verification.'
                  : 'Cloud check failed.\n$failure',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ),
  );
}
