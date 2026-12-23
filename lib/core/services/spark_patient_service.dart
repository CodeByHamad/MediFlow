import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Patient mutations for the Firebase Spark deployment. Firestore rules validate
/// every field and require appointment/slot changes to commit together.
class SparkPatientService {
  SparkPatientService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : db = firestore ?? FirebaseFirestore.instance,
      auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  String get uid {
    final user = auth.currentUser;
    if (user == null) _fail('unauthenticated', 'Sign in to continue.');
    return user.uid;
  }

  static Never _fail(String code, String message) =>
      throw FirebaseException(plugin: 'mediflow', code: code, message: message);

  Future<void> completeProfile(String name) async {
    final cleanName = name.trim();
    if (cleanName.length < 2 || cleanName.length > 60) {
      _fail('invalid-argument', 'Enter a name between 2 and 60 characters.');
    }
    final ref = db.doc('users/$uid');
    await db.runTransaction((tx) async {
      final current = await tx.get(ref);
      if (current.exists) {
        if (current.data()?['role'] != 'patient' ||
            current.data()?['active'] != true) {
          _fail('permission-denied', 'This account is not active.');
        }
        return;
      }
      tx.set(ref, {
        'name': cleanName,
        'email': auth.currentUser!.email,
        'role': 'patient',
        'active': true,
        'phone': '',
        'notifications': true,
        'darkMode': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> book({
    required String requestId,
    required String slotId,
    required String reason,
  }) async {
    final patientId = uid;
    final cleanReason = reason.trim();
    if (cleanReason.length < 5 || cleanReason.length > 300) {
      _fail(
        'invalid-argument',
        'Enter a visit reason between 5 and 300 characters.',
      );
    }
    final ref = db.doc('appointments/$requestId');
    final slotRef = db.doc('time_slots/$slotId');
    await db.runTransaction((tx) async {
      final existing = await tx.get(ref);
      if (existing.exists) {
        final data = existing.data()!;
        if (data['patientId'] != patientId ||
            data['slotId'] != slotId ||
            data['reason'] != cleanReason) {
          _fail('already-exists', 'This booking request was already used.');
        }
        return;
      }
      final slot = await tx.get(slotRef);
      final s = _available(slot);
      final doctor = await tx.get(db.doc('doctors/${s['doctorId']}'));
      final hospital = await tx.get(db.doc('hospitals/${s['hospitalId']}'));
      final profile = await tx.get(db.doc('users/$patientId'));
      _checkCatalog(doctor, hospital);
      if (profile.data()?['active'] != true) {
        _fail('permission-denied', 'Complete your patient profile first.');
      }
      tx.set(ref, {
        ..._visitFields(s, slotId, doctor.data()!),
        'patientId': patientId,
        'patientName': profile.data()!['name'],
        'reason': cleanReason,
        'status': 'confirmed',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(slotRef, {
        'bookedBy': requestId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _notify(
        tx,
        requestId,
        'confirmation',
        'Your appointment is confirmed. Open MediFlow for details.',
      );
    });
  }

  Future<void> change(
    String appointmentId, {
    String? newSlotId,
    String? hospitalScope,
  }) async {
    final patientId = uid;
    final ref = db.doc('appointments/$appointmentId');
    await db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final current = snapshot.data() ?? <String, dynamic>{};
      final ownsVisit = hospitalScope == null
          ? current['patientId'] == patientId
          : current['hospitalId'] == hospitalScope;
      if (!snapshot.exists || !ownsVisit) {
        _fail('not-found', 'Appointment not found.');
      }
      final a = snapshot.data()!;
      if (newSlotId == null && a['status'] == 'cancelled') return;
      if (a['status'] != 'confirmed' ||
          !(a['startsAt'] as Timestamp).toDate().isAfter(DateTime.now())) {
        _fail(
          'failed-precondition',
          'Only upcoming confirmed appointments can be changed.',
        );
      }
      if (newSlotId == a['slotId']) return;
      final oldSlotRef = db.doc('time_slots/${a['slotId']}');
      final oldSlot = await tx.get(oldSlotRef);
      if (oldSlot.data()?['bookedBy'] != appointmentId) {
        _fail(
          'failed-precondition',
          'The appointment slot changed. Refresh and try again.',
        );
      }
      Map<String, dynamic>? changed;
      DocumentReference<Map<String, dynamic>>? newSlotRef;
      if (newSlotId != null) {
        newSlotRef = db.doc('time_slots/$newSlotId');
        final newSlot = await tx.get(newSlotRef);
        final s = _available(newSlot);
        if (s['doctorId'] != a['doctorId'] ||
            s['hospitalId'] != a['hospitalId']) {
          _fail('invalid-argument', 'Choose a time with the same doctor.');
        }
        final doctor = await tx.get(db.doc('doctors/${s['doctorId']}'));
        final hospital = await tx.get(db.doc('hospitals/${s['hospitalId']}'));
        _checkCatalog(doctor, hospital);
        changed = _visitFields(s, newSlotId, doctor.data()!);
      }
      tx.update(oldSlotRef, {
        'bookedBy': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (newSlotRef != null) {
        tx.update(newSlotRef, {
          'bookedBy': appointmentId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      tx.update(ref, {
        ...?changed,
        if (newSlotId == null) 'status': 'cancelled',
        if (newSlotId == null) 'cancelledAt': FieldValue.serverTimestamp(),
        if (newSlotId != null) 'rescheduledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _notify(
        tx,
        appointmentId,
        newSlotId == null ? 'cancellation' : 'reschedule',
        newSlotId == null ? 'Your appointment has been cancelled.' : 'Your appointment has been rescheduled. Open MediFlow for the new time.',
        ownerId: a['patientId'] as String,
      );
    });
  }

  void _notify(
    Transaction tx,
    String appointmentId,
    String type,
    String message, {
    String? ownerId,
  }) {
    tx.set(db.collection('notifications').doc(), {
      'ownerId': ownerId ?? uid,
      'appointmentId': appointmentId,
      'type': type,
      'message': message,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Map<String, dynamic> _available(
    DocumentSnapshot<Map<String, dynamic>> slot,
  ) {
    final s = slot.data();
    if (s == null ||
        s['bookedBy'] != null ||
        s['blocked'] != false ||
        !(s['startsAt'] as Timestamp).toDate().isAfter(DateTime.now())) {
      _fail(
        'already-exists',
        'This appointment time is no longer available. Choose another time.',
      );
    }
    return s;
  }

  static void _checkCatalog(
    DocumentSnapshot<Map<String, dynamic>> doctor,
    DocumentSnapshot<Map<String, dynamic>> hospital,
  ) {
    if (doctor.data()?['active'] != true ||
        doctor.data()?['isPublished'] != true ||
        hospital.data()?['active'] != true ||
        hospital.data()?['isPublished'] != true) {
      _fail(
        'failed-precondition',
        'This doctor or hospital is currently unavailable.',
      );
    }
  }

  static Map<String, dynamic> _visitFields(
    Map<String, dynamic> s,
    String slotId,
    Map<String, dynamic> doctor,
  ) => {
    'doctorId': s['doctorId'],
    'doctorName': doctor['name'],
    'hospitalId': s['hospitalId'],
    'departmentId': s['departmentId'],
    'slotId': slotId,
    'sessionId': s['sessionId'],
    'appointmentDate': s['date'],
    'startsAt': s['startsAt'],
    'endsAt': s['endsAt'],
    'consultationFee': doctor['fee'],
    'currency': doctor['currency'] ?? 'PKR',
  };
}
