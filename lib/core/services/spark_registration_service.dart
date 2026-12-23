import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/authentication/domain/app_session.dart';
import 'spark_patient_service.dart';

class SparkRegistrationService {
  SparkRegistrationService(this.db, this.auth);
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  Future<void> create({
    required UserRole role,
    required String name,
    String hospitalName = '',
    String area = '',
    String? hospitalId,
  }) async {
    if (role == UserRole.patient) {
      await SparkPatientService(
        firestore: db,
        auth: auth,
      ).completeProfile(name);
      return;
    }
    final user = auth.currentUser!;
    final uid = user.uid;
    final ref = db.doc('users/$uid');
    final stamp = FieldValue.serverTimestamp();
    await db.runTransaction((tx) async {
      if ((await tx.get(ref)).exists) {
        throw FirebaseException(
          plugin: 'mediflow',
          code: 'already-exists',
          message: 'This account already has a role. Sign in to continue.',
        );
      }
      final profile = <String, dynamic>{
        'name': name.trim(),
        'email': user.email,
        'role': role.name,
        'phone': '',
        'notifications': true,
        'darkMode': false,
        'createdAt': stamp,
        'updatedAt': stamp,
      };
      if (role == UserRole.admin) {
        if (hospitalName.trim().length < 3 || area.trim().length < 3) {
          throw FirebaseException(
            plugin: 'mediflow',
            code: 'invalid-argument',
            message: 'Enter your hospital name and location.',
          );
        }
        tx.set(db.doc('hospitals/$uid'), {
          'name': hospitalName.trim(),
          'area': area.trim(),
          'ownerUid': uid,
          'description':
              'Welcome to ${hospitalName.trim()}. Explore our departments and available specialists.',
          'active': true,
          'isPublished': true,
          'specialties': <String>[],
          'facilities': <String>[],
          'phone': '',
          'hours': 'Contact the hospital for opening hours',
          'createdAt': stamp,
          'updatedAt': stamp,
        });
        tx.set(ref, {...profile, 'active': true, 'hospitalId': uid});
      } else {
        if (hospitalId == null || hospitalId.isEmpty) {
          throw FirebaseException(
            plugin: 'mediflow',
            code: 'invalid-argument',
            message: 'Choose the hospital you work with.',
          );
        }
        tx.set(ref, {
          ...profile,
          'active': false,
          'hospitalId': hospitalId,
          'doctorId': uid,
        });
        tx.set(db.doc('doctor_requests/$uid'), {
          'name': name.trim(),
          'email': user.email,
          'hospitalId': hospitalId,
          'status': 'pending',
          'createdAt': stamp,
          'updatedAt': stamp,
        });
      }
    });
  }
}
