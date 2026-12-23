// Live-cloud regression using three disposable QA accounts and one QA tenant.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mediflow/core/services/environment.dart';
import 'package:mediflow/core/services/firebase_bootstrap.dart';
import 'package:mediflow/core/services/spark_hospital_service.dart';
import 'package:mediflow/core/services/spark_patient_service.dart';
import 'package:mediflow/features/authentication/domain/app_session.dart';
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
    throw StateError('Use the dedicated MediFlow cloud configuration.');
  }
  final suffix = DateTime.now().microsecondsSinceEpoch;
  final apps = <FirebaseApp>[];
  String? hospitalUid, doctorUid, patientUid, error;
  var stage = 'initialize', status = 'FAIL';
  try {
    await FirebaseBootstrap.initialize();
    if (FirebaseBootstrap.error != null) {
      throw StateError(FirebaseBootstrap.error!);
    }
    final originalUid = FirebaseAuth.instance.currentUser?.uid;
    Future<FirebaseApp> account(
      String key,
      String name,
      UserRole role, {
      String? hospitalId,
    }) async {
      final email = 'mediflow-hospital-$key-qa-$suffix@example.invalid',
          password = 'MediFlowQA${suffix}Aa!';
      if (key == 'doctor') {
        // Simulate an interrupted signup: Auth exists, but no role profile yet.
        final interrupted = await Firebase.initializeApp(
          name: 'interrupted-doctor-$suffix',
          options: Firebase.app().options,
        );
        apps.add(interrupted);
        final interruptedAuth = FirebaseAuth.instanceFor(app: interrupted);
        await interruptedAuth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await interruptedAuth.signOut();
      }
      await AuthService.register(
        name,
        email,
        password,
        role: role,
        hospitalName: 'MediFlow QA Hospital',
        area: 'Test workspace, Karachi',
        hospitalId: hospitalId,
      );
      if (FirebaseAuth.instance.currentUser?.uid != originalUid) {
        throw StateError('Registration changed the main session.');
      }
      final app = await Firebase.initializeApp(
        name: 'hospital-$key-qa-$suffix',
        options: Firebase.app().options,
      );
      apps.add(app);
      await FirebaseAuth.instanceFor(app: app)
          .signInWithEmailAndPassword(email: email, password: password);
      return app;
    }

    stage = 'hospital registration and login';
    final hospitalApp = await account(
      'admin',
      'MediFlow Hospital QA',
      UserRole.admin,
    );
    final hospitalAuth = FirebaseAuth.instanceFor(app: hospitalApp),
        hospitalDb = FirebaseFirestore.instanceFor(app: hospitalApp);
    hospitalUid = hospitalAuth.currentUser!.uid;
    final h = hospitalUid;
    final service = SparkHospitalService(
      firestore: hospitalDb,
      auth: hospitalAuth,
    );
    if ((await hospitalDb
                .doc('hospitals/$h')
                .get(const GetOptions(source: Source.server)))
            .data()?['ownerUid'] !=
        h) {
      throw StateError('Hospital owner mismatch.');
    }
    stage = 'department and settings';
    await service.call('manageDepartment', {'name': 'General', 'active': true});
    final departments = await hospitalDb
        .collection('departments')
        .where('hospitalId', isEqualTo: h)
        .get(const GetOptions(source: Source.server));
    final departmentId = departments.docs.single.id;
    await service.call('updateHospital', {
      'name': 'MediFlow QA Hospital',
      'area': 'Test workspace, Karachi',
      'description': 'An isolated hospital for automated MediFlow QA. Not a real healthcare provider.',
      'phone': '',
      'hours': 'QA appointments only',
    });
    stage = 'doctor request';
    final doctorApp = await account(
      'doctor',
      'MediFlow Doctor QA',
      UserRole.doctor,
      hospitalId: h,
    );
    final doctorAuth = FirebaseAuth.instanceFor(app: doctorApp),
        doctorDb = FirebaseFirestore.instanceFor(app: doctorApp);
    doctorUid = doctorAuth.currentUser!.uid;
    if ((await doctorDb
                .doc('users/$doctorUid')
                .get(const GetOptions(source: Source.server)))
            .data()?['active'] !=
        false) {
      throw StateError('Doctor must await approval.');
    }
    stage = 'doctor approval';
    await service.call('approveDoctor', {
      'doctorId': doctorUid,
      'name': 'MediFlow Doctor QA',
      'departmentId': departmentId,
      'fee': 2000,
      'currency': 'PKR',
      'experience': 5,
      'bio': 'A fictional specialist used only for isolated MediFlow QA.',
      'qualifications': 'QA profile',
      'active': true,
    });
    if ((await doctorDb
                .doc('users/$doctorUid')
                .get(const GetOptions(source: Source.server)))
            .data()?['active'] !=
        true) {
      throw StateError('Approval did not activate the doctor.');
    }
    stage = 'schedule generation';
    await service.call('saveSchedule', {
      'doctorId': doctorUid,
      'schedule': {
        'days': [0, 1, 2, 3, 4, 5, 6],
        'startMinute': 540,
        'endMinute': 720,
        'duration': 30,
        'breakStart': 600,
        'breakEnd': 630,
        'leaveDates': <String>[],
      },
    });
    final tomorrow = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5, days: 1))
        .toIso8601String()
        .substring(0, 10);
    final slots = await hospitalDb
        .collection('time_slots')
        .where('hospitalId', isEqualTo: h)
        .where('doctorId', isEqualTo: doctorUid)
        .get(const GetOptions(source: Source.server));
    final free = slots.docs
        .where(
          (s) => s.data()['date'] == tomorrow && s.data()['bookedBy'] == null,
        )
        .toList();
    if (free.length < 2) throw StateError('Availability was not generated.');
    stage = 'patient registration and booking';
    final patientApp = await account(
      'patient',
      'MediFlow Patient QA',
      UserRole.patient,
    );
    final patientAuth = FirebaseAuth.instanceFor(app: patientApp),
        patientDb = FirebaseFirestore.instanceFor(app: patientApp);
    patientUid = patientAuth.currentUser!.uid;
    final patient = SparkPatientService(
      firestore: patientDb,
      auth: patientAuth,
    );
    final visit = 'qa_hospital_visit_$suffix';
    await patient.book(
      requestId: visit,
      slotId: free[0].id,
      reason: 'Isolated hospital workflow QA',
    );
    stage = 'hospital appointment visibility and reschedule';
    final appointments = await hospitalDb
        .collection('appointments')
        .where('hospitalId', isEqualTo: h)
        .get(const GetOptions(source: Source.server));
    if (appointments.docs.length != 1) {
      throw StateError('Hospital did not receive its patient booking.');
    }
    await service.call('changeAppointment', {
      'appointmentId': visit,
      'action': 'reschedule',
      'newSlotId': free[1].id,
    });
    await service.call('changeAppointment', {
      'appointmentId': visit,
      'action': 'cancel',
    });
    if ((await patientDb
                .doc('appointments/$visit')
                .get(const GetOptions(source: Source.server)))
            .data()?['status'] !=
        'cancelled') {
      throw StateError('Patient did not receive the cancellation.');
    }
    stage = 'check-in slot';
    final begins = DateTime.now().toUtc().add(const Duration(minutes: 10)),
        local = DateTime.now().toUtc().add(
          const Duration(hours: 5, minutes: 10),
        );
    final day = local.toIso8601String().substring(0, 10),
        sessionId = '${doctorUid}_${local.toIso8601String().substring(0, 10)}',
        slotId = 'qa_hospital_slot_$suffix';
    await hospitalDb.doc('time_slots/$slotId').set({
      'hospitalId': h,
      'doctorId': doctorUid,
      'departmentId': departmentId,
      'date': day,
      'sessionId': sessionId,
      'minute': local.hour * 60 + local.minute,
      'startsAt': Timestamp.fromDate(begins),
      'endsAt': Timestamp.fromDate(begins.add(const Duration(minutes: 30))),
      'bookedBy': null,
      'blocked': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final queueVisit = 'qa_hospital_queue_$suffix';
    await patient.book(
      requestId: queueVisit,
      slotId: slotId,
      reason: 'Isolated queue workflow QA',
    );
    stage = 'QR/manual check-in';
    await service.call('checkIn', {'appointmentId': queueVisit});
    final queue =
        (await patientDb
                .doc('queues/$sessionId')
                .get(const GetOptions(source: Source.server)))
            .data();
    if ((queue?['waitingIds'] as List?)?.contains(queueVisit) != true) {
      throw StateError('Patient cannot see their queue.');
    }
    stage = 'call and defer';
    await service.call('queueAction', {
      'sessionId': sessionId,
      'action': 'call_next',
    });
    await service.call('queueAction', {
      'sessionId': sessionId,
      'action': 'defer',
    });
    stage = 'doctor consultation controls';
    final clinician = SparkHospitalService(
      firestore: doctorDb,
      auth: doctorAuth,
    );
    await clinician.call('queueAction', {
      'sessionId': sessionId,
      'action': 'call_next',
    });
    await clinician.call('queueAction', {
      'sessionId': sessionId,
      'action': 'start',
    });
    await clinician.call('queueAction', {
      'sessionId': sessionId,
      'action': 'complete',
    });
    if ((await patientDb
                .doc('appointments/$queueVisit')
                .get(const GetOptions(source: Source.server)))
            .data()?['status'] !=
        'completed') {
      throw StateError('Consultation completion did not sync.');
    }
    stage = 'doctor follow-up recommendation';
    await clinician.call('recommendFollowUp', {
      'appointmentId': queueVisit,
      'days': '14',
    });
    if ((await patientDb
                .doc('appointments/$queueVisit')
                .get(const GetOptions(source: Source.server)))
            .data()?['followUpDays'] !=
        14) {
      throw StateError('Follow-up recommendation did not sync to the patient.');
    }
    stage = 'returning patient walk-in';
    final walk = 'qa_hospital_walk_$suffix';
    await service.call('createWalkIn', {
      'requestId': walk,
      'sourceAppointmentId': visit,
      'slotId': free[0].id,
      'reason': 'Returning patient walk-in QA',
    });
    await service.call('changeAppointment', {
      'appointmentId': walk,
      'action': 'cancel',
    });
    if (FirebaseAuth.instance.currentUser?.uid != originalUid) {
      throw StateError('Main session changed during QA.');
    }
    status = 'PASS';
  } catch (e) {
    error = '$stage: $e';
  } finally {
    for (final app in apps.reversed) {
      await FirebaseAuth.instanceFor(app: app).signOut();
      await app.delete();
    }
  }
  debugPrint(
    'MEDIFLOW_HOSPITAL_SMOKE ${jsonEncode({'status': status, 'run': suffix, 'hospitalUid': hospitalUid, 'doctorUid': doctorUid, 'patientUid': patientUid, 'error': ?error})}',
  );
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              status == 'PASS'
                  ? 'Hospital workflow check passed.\nRole registration, doctor approval, schedules, appointments, queues and consultation controls are connected to Firebase.'
                  : 'Hospital check failed.\n$error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ),
  );
}
