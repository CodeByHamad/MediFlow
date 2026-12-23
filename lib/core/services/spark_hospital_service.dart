import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'spark_patient_service.dart';

class SparkHospitalService {
  SparkHospitalService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : db = firestore ?? FirebaseFirestore.instance,
      auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  static Never fail(String message) => throw FirebaseException(
    plugin: 'mediflow',
    code: 'failed-precondition',
    message: message,
  );
  String text(dynamic value, String label, int min, int max) {
    if (value is! String ||
        value.trim().length < min ||
        value.trim().length > max) {
      fail('$label must contain $min–$max characters.');
    }
    return (value).trim();
  }

  Future<Map<String, dynamic>> actor({bool admin = true}) async {
    final uid = auth.currentUser?.uid;
    if (uid == null) fail('Sign in to continue.');
    final p =
        (await db
                .doc('users/$uid')
                .get(const GetOptions(source: Source.server)))
            .data();
    if (p == null ||
        p['active'] != true ||
        !(admin ? ['admin'] : ['admin', 'doctor']).contains(p['role']) ||
        p['hospitalId'] is! String) {
      fail('This account cannot manage the hospital.');
    }
    return {...p, 'uid': uid};
  }

  Future<void> call(String action, Map<String, dynamic> input) async {
    final who = await actor(
      admin: ![
        'queueAction',
        'saveSchedule',
        'recommendFollowUp',
        'markAppointmentNoShow',
      ].contains(action),
    );
    switch (action) {
      case 'manageDepartment':
        await department(who, input);
      case 'manageDoctor':
        await doctor(who, input);
      case 'approveDoctor':
        await doctor(who, input, approve: true);
      case 'updateHospital':
        await hospital(who, input);
      case 'saveSchedule':
        await schedule(who, input);
      case 'changeAppointment':
        await SparkPatientService(firestore: db, auth: auth).change(
          input['appointmentId'] as String,
          newSlotId: input['action'] == 'reschedule'
              ? input['newSlotId'] as String
              : null,
          hospitalScope: who['hospitalId'] as String,
        );
      case 'checkIn':
        await checkIn(who, input['appointmentId'] as String);
      case 'queueAction':
        await queueAction(who, input);
      case 'createWalkIn':
        await walkIn(who, input);
      case 'sendHospitalReminders':
        await reminders(who);
      case 'recommendFollowUp':
        await updateVisit(who, input, followUp: true);
      case 'markAppointmentNoShow':
        await updateVisit(who, input, followUp: false);
      default:
        fail('This action is not available.');
    }
  }

  Future<void> updateVisit(
    Map<String, dynamic> who,
    Map<String, dynamic> input, {
    required bool followUp,
  }) async {
    final id = text(input['appointmentId'], 'Appointment ID', 1, 150);
    final days = int.tryParse('${input['days']}');
    if (followUp && (days == null || days < 1 || days > 365)) {
      fail('Choose a follow-up interval between 1 and 365 days.');
    }
    final reference = db.doc('appointments/$id');
    await db.runTransaction((tx) async {
      final visit = (await tx.get(reference)).data();
      if (visit == null ||
          visit['hospitalId'] != who['hospitalId'] ||
          (who['role'] == 'doctor' && visit['doctorId'] != who['doctorId'])) {
        fail('This appointment is not assigned to your account.');
      }
      if (followUp) {
        if (who['role'] != 'doctor' || visit['status'] != 'completed') {
          fail(
            'Only the treating doctor can recommend a follow-up after a completed visit.',
          );
        }
        tx.update(reference, {
          'followUpDays': days,
          'followUpAt': Timestamp.fromDate(
            DateTime.now().toUtc().add(Duration(days: days!)),
          ),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        if (visit['status'] == 'no_show') return;
        if (visit['status'] != 'confirmed' ||
            (visit['endsAt'] as Timestamp).toDate().isAfter(DateTime.now())) {
          fail(
            'A missed visit can be recorded only after its scheduled end time.',
          );
        }
        tx.update(reference, {
          'status': 'no_show',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      notify(
        tx,
        visit['patientId'] as String,
        id,
        followUp ? 'follow_up' : 'no_show',
        followUp
            ? 'Your doctor recommends a follow-up in $days days. Book a new visit when you are ready.'
            : 'Your scheduled visit was marked as missed. Contact your hospital if this needs correction.',
      );
      audit(
        tx,
        who,
        followUp ? 'appointment.follow_up' : 'appointment.no_show',
        id,
      );
    });
  }

  void audit(
    dynamic writer,
    Map<String, dynamic> who,
    String action,
    String target,
  ) {
    writer.set(db.collection('audit_logs').doc(), {
      'actorId': who['uid'],
      'hospitalId': who['hospitalId'],
      'action': action,
      'targetId': target,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void notify(
    dynamic writer,
    String patientId,
    String appointmentId,
    String type,
    String message,
  ) {
    writer.set(db.collection('notifications').doc(), {
      'ownerId': patientId,
      'appointmentId': appointmentId,
      'type': type,
      'message': message,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> department(
    Map<String, dynamic> who,
    Map<String, dynamic> input,
  ) async {
    final ref = db
        .collection('departments')
        .doc(input['departmentId'] as String?);
    final batch = db.batch();
    final data = {
      'hospitalId': who['hospitalId'],
      'name': text(input['name'], 'Department name', 2, 60),
      'active': input['active'] == true,
      'isPublished': true,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (input['departmentId'] != null) {
      final old = await ref.get(const GetOptions(source: Source.server));
      if (old.data()?['hospitalId'] != who['hospitalId']) {
        fail('Department belongs to another hospital.');
      }
      batch.update(ref, {
        'name': data['name'],
        'active': data['active'],
        'updatedAt': data['updatedAt'],
      });
    } else {
      batch.set(ref, data);
    }
    audit(batch, who, 'department.saved', ref.id);
    await batch.commit();
  }

  Future<void> doctor(
    Map<String, dynamic> who,
    Map<String, dynamic> input, {
    bool approve = false,
  }) async {
    final id = input['doctorId'] as String?;
    final ref = db.collection('doctors').doc(id);
    final department = await db
        .doc('departments/${input['departmentId']}')
        .get(const GetOptions(source: Source.server));
    if (department.data()?['hospitalId'] != who['hospitalId'] ||
        department.data()?['active'] != true) {
      fail('Choose an active department in this hospital.');
    }
    final fee = input['fee'], experience = input['experience'];
    if (fee is! int ||
        fee < 0 ||
        fee > 100000 ||
        experience is! int ||
        experience < 0 ||
        experience > 70) {
      fail('Check the fee and experience.');
    }
    final current = id == null || approve
        ? null
        : (await ref.get(const GetOptions(source: Source.server))).data();
    if (current != null && current['hospitalId'] != who['hospitalId']) {
      fail('Doctor belongs to another hospital.');
    }
    final currency = text(
      input['currency'] ?? 'PKR',
      'Currency',
      3,
      3,
    ).toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      fail('Use a three-letter currency code.');
    }
    final batch = db.batch();
    batch.set(ref, {
      'uid': approve ? ref.id : current?['uid'] ?? '',
      'name': text(input['name'], 'Doctor name', 2, 80),
      'hospitalId': who['hospitalId'],
      'departmentId': department.id,
      'specialty': department.data()!['name'],
      'fee': fee,
      'currency': currency,
      'experience': experience,
      'bio': text(input['bio'], 'Biography', 10, 1000),
      'qualifications': text(
        input['qualifications'] ?? '',
        'Qualifications',
        0,
        200,
      ),
      'active': approve || input['active'] == true,
      'isPublished': true,
      'consultationMinutes': current?['consultationMinutes'] ?? 30,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (approve) {
      final request = await db
          .doc('doctor_requests/${ref.id}')
          .get(const GetOptions(source: Source.server));
      if (request.data()?['hospitalId'] != who['hospitalId'] ||
          request.data()?['status'] != 'pending') {
        fail('This request is no longer pending.');
      }
      batch.update(request.reference, {
        'status': 'approved',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(db.doc('users/${ref.id}'), {
        'active': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else if (current?['uid'] is String &&
        (current!['uid'] as String).isNotEmpty) {
      batch.update(db.doc('users/${current['uid']}'), {
        'active': input['active'] == true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    audit(batch, who, approve ? 'doctor.approved' : 'doctor.saved', ref.id);
    await batch.commit();
  }

  Future<void> hospital(
    Map<String, dynamic> who,
    Map<String, dynamic> input,
  ) async {
    final batch = db.batch();
    batch.update(db.doc('hospitals/${who['hospitalId']}'), {
      'name': text(input['name'], 'Hospital name', 3, 100),
      'area': text(input['area'], 'Location', 3, 160),
      'description': text(input['description'], 'Description', 10, 2000),
      'phone': text(input['phone'] ?? '', 'Phone', 0, 30),
      'hours': text(input['hours'], 'Hours', 3, 150),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    audit(batch, who, 'hospital.updated', who['hospitalId'] as String);
    await batch.commit();
  }

  Future<void> schedule(
    Map<String, dynamic> who,
    Map<String, dynamic> input,
  ) async {
    final doctorId = input['doctorId'] as String;
    if (who['role'] == 'doctor' && who['doctorId'] != doctorId) {
      fail('You can manage only your own appointment hours.');
    }
    final d =
        (await db
                .doc('doctors/$doctorId')
                .get(const GetOptions(source: Source.server)))
            .data();
    if (d?['hospitalId'] != who['hospitalId']) {
      fail('Choose a doctor from this hospital.');
    }
    final s = Map<String, dynamic>.from(input['schedule'] as Map);
    final days = List<int>.from(s['days'] as List),
        start = s['startMinute'] as int,
        end = s['endMinute'] as int,
        duration = s['duration'] as int,
        bs = s['breakStart'] as int,
        be = s['breakEnd'] as int;
    if (days.isEmpty ||
        days.any((v) => v < 0 || v > 6) ||
        start < 0 ||
        end > 1440 ||
        end <= start ||
        end - start > 720 ||
        ![15, 20, 30, 45, 60].contains(duration) ||
        bs < start ||
        be > end ||
        be < bs) {
      fail('Check working days, hours and break times.');
    }
    final leave = List<String>.from(s['leaveDates'] as List? ?? []);
    final today = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5))
        .toIso8601String()
        .substring(0, 10);
    final generated = <String, Map<String, dynamic>>{};
    for (var day = 0; day <= 14; day++) {
      final date = DateTime.parse('${today}T12:00:00Z')
          .add(Duration(days: day));
      final key = date.toIso8601String().substring(0, 10);
      if (!days.contains(date.weekday % 7) || leave.contains(key)) continue;
      for (var minute = start; minute + duration <= end; minute += duration) {
        if (minute < be && minute + duration > bs) continue;
        final begins = DateTime.parse('${key}T00:00:00+05:00')
            .add(Duration(minutes: minute));
        if (!begins.isAfter(DateTime.now())) continue;
        generated['${doctorId}_${key}_$minute'] = {
          'doctorId': doctorId,
          'hospitalId': who['hospitalId'],
          'departmentId': d!['departmentId'],
          'date': key,
          'sessionId': '${doctorId}_$key',
          'minute': minute,
          'startsAt': Timestamp.fromDate(begins),
          'endsAt': Timestamp.fromDate(begins.add(Duration(minutes: duration))),
          'bookedBy': null,
          'blocked': false,
          'updatedAt': FieldValue.serverTimestamp(),
        };
      }
    }
    final existing = await db
        .collection('time_slots')
        .where('hospitalId', isEqualTo: who['hospitalId'])
        .where('doctorId', isEqualTo: doctorId)
        .get(const GetOptions(source: Source.server));
    final batch = db.batch();
    var count = 2;
    for (final old in existing.docs) {
      if ((old.data()['startsAt'] as Timestamp).toDate().isBefore(
        DateTime.now(),
      )) {
        continue;
      }
      if (old.data()['bookedBy'] != null) {
        if (generated[old.id]?['endsAt'] != old.data()['endsAt']) {
          fail(
            'This change conflicts with an existing booking. Keep its reserved time.',
          );
        }
        generated.remove(old.id);
      } else if (!generated.containsKey(old.id)) {
        batch.delete(old.reference);
        count++;
      }
    }
    if (count + generated.length > 450) {
      fail('Shorten the schedule or increase the slot duration.');
    }
    for (final entry in generated.entries) {
      batch.set(db.doc('time_slots/${entry.key}'), entry.value);
    }
    batch.set(db.doc('doctor_schedules/$doctorId'), {
      ...s,
      'doctorId': doctorId,
      'hospitalId': who['hospitalId'],
      'updatedAt': FieldValue.serverTimestamp(),
    });
    audit(batch, who, 'schedule.updated', doctorId);
    await batch.commit();
  }

  Future<void> checkIn(Map<String, dynamic> who, String id) async {
    await db.runTransaction((tx) async {
      final ref = db.doc('appointments/$id'),
          snapshot = await tx.get(ref),
          a = snapshot.data();
      if (a == null || a['hospitalId'] != who['hospitalId']) {
        fail('Appointment not found in your hospital.');
      }
      if (a['status'] != 'confirmed') {
        fail('This visit is already checked in, cancelled or finished.');
      }
      final now = DateTime.now(),
          start = (a['startsAt'] as Timestamp).toDate(),
          end = (a['endsAt'] as Timestamp).toDate();
      if (now.isBefore(start.subtract(const Duration(minutes: 60))) ||
          now.isAfter(end.add(const Duration(minutes: 30)))) {
        fail(
          'Check-in opens 60 minutes before the visit and closes 30 minutes after it ends.',
        );
      }
      final qr = db.doc('queues/${a['sessionId']}'),
          q = (await tx.get(qr)).data();
      final token = (q?['lastToken'] as int? ?? 0) + 1;
      final waiting = List<String>.from(q?['waitingIds'] as List? ?? []);
      if (waiting.length >= 150) {
        fail('This queue has reached its session capacity.');
      }
      tx.set(qr, {
        'hospitalId': a['hospitalId'],
        'doctorId': a['doctorId'],
        'date': a['appointmentDate'],
        'lastToken': token,
        'currentToken': q?['currentToken'] ?? 0,
        'currentAppointmentId': q?['currentAppointmentId'],
        'consultationMinutes':
            q?['consultationMinutes'] ?? end.difference(start).inMinutes,
        'waitingIds': [...waiting, id],
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(db.doc('queue_entries/$id'), {
        'appointmentId': id,
        'hospitalId': a['hospitalId'],
        'doctorId': a['doctorId'],
        'patientId': a['patientId'],
        'sessionId': a['sessionId'],
        'token': token,
        'status': 'waiting',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(ref, {
        'status': 'waiting',
        'queueToken': token,
        'checkedInAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      notify(
        tx,
        a['patientId'] as String,
        id,
        'check_in',
        'You are checked in. Your queue is ready in MediFlow.',
      );
      audit(tx, who, 'appointment.checked_in', id);
    });
  }

  Future<void> queueAction(
    Map<String, dynamic> who,
    Map<String, dynamic> input,
  ) async {
    final action = input['action'] as String;
    if (![
      'call_next',
      'start',
      'complete',
      'defer',
      'no_show',
    ].contains(action)) {
      fail('Choose a valid queue action.');
    }
    await db.runTransaction((tx) async {
      final qr = db.doc('queues/${input['sessionId']}'),
          snap = await tx.get(qr),
          q = snap.data();
      if (q == null ||
          q['hospitalId'] != who['hospitalId'] ||
          (who['role'] == 'doctor' && q['doctorId'] != who['doctorId'])) {
        fail('Queue is not assigned to your team.');
      }
      final waiting = List<String>.from(q['waitingIds'] as List? ?? []);
      final current = q['currentAppointmentId'] as String?;
      if (action == 'call_next' && (current != null || waiting.isEmpty)) {
        fail(
          current != null
              ? 'Finish the current consultation first.'
              : 'No patients are waiting.',
        );
      }
      if (action != 'call_next' && current == null) {
        fail('Call a patient first.');
      }
      final id = action == 'call_next' ? waiting.first : current!;
      final ar = db.doc('appointments/$id'), er = db.doc('queue_entries/$id');
      final a = (await tx.get(ar)).data(), e = (await tx.get(er)).data();
      if (a == null || e == null) {
        fail('Queue data changed. Refresh and try again.');
      }
      final expected = action == 'call_next'
          ? 'waiting'
          : action == 'complete'
          ? 'in_consultation'
          : 'checked_in';
      if (a['status'] != expected) {
        fail('This queue action is no longer available.');
      }
      final next = action == 'call_next'
          ? 'checked_in'
          : action == 'start'
          ? 'in_consultation'
          : action == 'complete'
          ? 'completed'
          : action == 'defer'
          ? 'waiting'
          : 'no_show';
      var last = q['lastToken'] as int;
      var token = e['token'] as int;
      if (action == 'call_next') waiting.removeAt(0);
      if (action == 'defer') {
        token = ++last;
        waiting.add(id);
      }
      tx.update(ar, {
        'status': next,
        if (action == 'start') 'startedAt': FieldValue.serverTimestamp(),
        if (action == 'complete') 'completedAt': FieldValue.serverTimestamp(),
        if (action == 'defer') 'queueToken': token,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(er, {
        'status': action == 'call_next' ? 'called' : next,
        'token': token,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(qr, {
        'waitingIds': waiting,
        'lastToken': last,
        'currentToken': action == 'call_next' ? token : q['currentToken'],
        'currentAppointmentId': ['call_next', 'start'].contains(action)
            ? id
            : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (action == 'call_next' || action == 'complete') {
        notify(
          tx,
          a['patientId'] as String,
          id,
          action == 'complete' ? 'completed' : 'queue_turn',
          action == 'complete'
              ? 'Your consultation is complete. Thank you for choosing MediFlow.'
              : 'Your turn is approaching. Please open MediFlow.',
        );
      }
      audit(tx, who, 'queue.$action', id);
    });
  }

  Future<void> walkIn(
    Map<String, dynamic> who,
    Map<String, dynamic> input,
  ) async {
    final source = input['sourceAppointmentId'] as String?;
    if (source == null) {
      fail('Choose a patient from your hospital’s existing visits.');
    }
    final id = input['requestId'] as String, slotId = input['slotId'] as String;
    await db.runTransaction((tx) async {
      final a = (await tx.get(db.doc('appointments/$source'))).data();
      final sr = db.doc('time_slots/$slotId'), s = (await tx.get(sr)).data();
      if (a?['hospitalId'] != who['hospitalId'] ||
          s?['hospitalId'] != who['hospitalId']) {
        fail('Select a patient and slot from your hospital.');
      }
      if (s!['bookedBy'] != null ||
          s['blocked'] != false ||
          (s['startsAt'] as Timestamp).toDate().isBefore(DateTime.now())) {
        fail('This slot is no longer available.');
      }
      final d = (await tx.get(db.doc('doctors/${s['doctorId']}'))).data();
      if (d?['active'] != true) fail('Doctor is unavailable.');
      tx.set(db.doc('appointments/$id'), {
        'patientId': a!['patientId'],
        'patientName': a['patientName'],
        'doctorId': s['doctorId'],
        'doctorName': d!['name'],
        'hospitalId': s['hospitalId'],
        'departmentId': s['departmentId'],
        'slotId': slotId,
        'sessionId': s['sessionId'],
        'appointmentDate': s['date'],
        'startsAt': s['startsAt'],
        'endsAt': s['endsAt'],
        'consultationFee': d['fee'],
        'currency': d['currency'] ?? 'PKR',
        'reason': text(input['reason'], 'Visit reason', 5, 300),
        'status': 'confirmed',
        'sourceAppointmentId': source,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(sr, {
        'bookedBy': id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      notify(
        tx,
        a['patientId'] as String,
        id,
        'confirmation',
        'Your appointment is confirmed. Open MediFlow for details.',
      );
      audit(tx, who, 'appointment.walk_in', id);
    });
  }

  Future<void> reminders(Map<String, dynamic> who) async {
    final records = await db
        .collection('appointments')
        .where('hospitalId', isEqualTo: who['hospitalId'])
        .get(const GetOptions(source: Source.server));
    final now = DateTime.now();
    final batch = db.batch();
    var count = 0;
    for (final record in records.docs) {
      final a = record.data(), starts = (a['startsAt'] as Timestamp).toDate();
      if (a['status'] == 'confirmed' &&
          starts.isAfter(now) &&
          starts.isBefore(now.add(const Duration(hours: 24)))) {
        notify(
          batch,
          a['patientId'] as String,
          record.id,
          'hospital_reminder',
          'You have an upcoming appointment. Open MediFlow to review the details.',
        );
        count++;
        if (count >= 100) break;
      }
    }
    if (count == 0) fail('There are no upcoming visits in the next 24 hours.');
    audit(batch, who, 'reminders.sent', who['hospitalId'] as String);
    await batch.commit();
  }
}
