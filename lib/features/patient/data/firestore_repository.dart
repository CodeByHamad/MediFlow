import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/services/environment.dart';
import '../../../core/services/spark_patient_service.dart';
import '../../../core/services/spark_hospital_service.dart';

import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../domain/models.dart';
import '../domain/patient_repository.dart';

DateTime pakistanTime(DateTime utc) =>
    utc.toUtc().add(const Duration(hours: 5));
String dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
DateTime careDateToday() {
  final now = pakistanTime(DateTime.now());
  return DateTime(now.year, now.month, now.day);
}

class ServerSlot {
  ServerSlot(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
  DateTime get startsAt => (data['startsAt'] as Timestamp).toDate();
  String get label => DateFormat('hh:mm a').format(pakistanTime(startsAt));
  bool get available =>
      data['bookedBy'] == null &&
      data['blocked'] != true &&
      startsAt.isAfter(DateTime.now());
}

class FirestorePatientRepository extends ChangeNotifier
    implements PatientRepository {
  FirestorePatientRepository(this.session) {
    final db = FirebaseFirestore.instance;
    final staff = session.role != UserRole.patient;
    _listen(
      staff
          ? db
                .collection('doctors')
                .where('hospitalId', isEqualTo: session.hospitalId)
          : db.collection('doctors').where('isPublished', isEqualTo: true),
      (snapshot) {
        _doctors = snapshot.docs.map((doc) {
          final d = doc.data();
          final hospital = _hospitals
              .where((h) => h.id == d['hospitalId'])
              .firstOrNull;
          return Doctor(
            id: doc.id,
            name: d['name'] as String,
            specialty: d['specialty'] as String,
            hospitalId: d['hospitalId'] as String,
            hospital: hospital?.name ?? 'Hospital',
            fee: (d['fee'] as num).toInt(),
            rating: 0,
            experience: (d['experience'] as num? ?? 0).toInt(),
            image: '',
            color: 0xFFE6EFEB,
            bio: d['bio'] as String? ?? '',
            qualifications: d['qualifications'] as String? ?? '',
            active: d['active'] == true,
            currency: d['currency'] as String? ?? 'PKR',
            consultationMinutes: (d['consultationMinutes'] as num? ?? 30)
                .toInt(),
          );
        }).toList();
      },
    );
    _listen(db.collection('hospitals').where('isPublished', isEqualTo: true), (
      snapshot,
    ) {
      _hospitals = snapshot.docs.map((doc) {
        final d = doc.data();
        return Hospital(
          doc.id,
          d['name'] as String,
          d['area'] as String,
          d['description'] as String,
          List<String>.from(d['specialties'] as List? ?? []),
          latitude: (d['latitude'] as num?)?.toDouble(),
          longitude: (d['longitude'] as num?)?.toDouble(),
          phone: d['phone'] as String? ?? '',
          hours: d['hours'] as String? ?? '',
          facilities: List<String>.from(d['facilities'] as List? ?? []),
        );
      }).toList();
      _doctors = _doctors
          .map(
            (d) => Doctor(
              id: d.id,
              name: d.name,
              specialty: d.specialty,
              hospitalId: d.hospitalId,
              hospital:
                  _hospitals
                      .where((h) => h.id == d.hospitalId)
                      .firstOrNull
                      ?.name ??
                  d.hospital,
              fee: d.fee,
              rating: d.rating,
              experience: d.experience,
              image: d.image,
              color: d.color,
              bio: d.bio,
              qualifications: d.qualifications,
              active: d.active,
              currency: d.currency,
              consultationMinutes: d.consultationMinutes,
            ),
          )
          .toList();
    });
    final key = session.role == UserRole.patient
        ? 'patientId'
        : session.role == UserRole.doctor
        ? 'doctorId'
        : 'hospitalId';
    final value = session.role == UserRole.patient
        ? session.uid
        : session.role == UserRole.doctor
        ? session.doctorId
        : session.hospitalId;
    Query<Map<String, dynamic>> appointmentQuery = db
        .collection('appointments')
        .where(key, isEqualTo: value);
    if (session.role == UserRole.doctor) {
      appointmentQuery = appointmentQuery.where(
        'hospitalId',
        isEqualTo: session.hospitalId,
      );
    }
    _listen(appointmentQuery, (snapshot) {
      _appointments = snapshot.docs.map(parseAppointment).toList();
    });
    final profileRef = db.doc('users/${session.uid}');
    void receiveProfile(DocumentSnapshot<Map<String, dynamic>> snapshot) {
      try {
        _profile = PatientProfile.fromJson(snapshot.data() ?? {});
        _loaded.add('profile');
        _cache['profile'] = snapshot.metadata.isFromCache;
        _errors.remove('profile');
        notifyListeners();
      } catch (error) {
        _onError('profile', error);
      }
    }

    _refreshers.add(
      () => _refresh('profile', () async {
        receiveProfile(
          await profileRef.get(const GetOptions(source: Source.server)),
        );
      }),
    );
    _subscriptions.add(
      profileRef
          .snapshots(includeMetadataChanges: true)
          .listen(
            receiveProfile,
            onError: (Object e) => _onError('profile', e),
          ),
    );
  }
  final AppSession session;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final List<Future<void> Function()> _refreshers = [];
  final Set<String> _loaded = {};
  List<Doctor> _doctors = [];
  List<Hospital> _hospitals = [];
  List<Appointment> _appointments = [];
  PatientProfile _profile = const PatientProfile(name: 'Patient');
  final Map<String, String> _errors = {};
  bool _disposed = false;
  final Map<String, bool> _cache = {};
  int _query = 0;
  void _listen(
    Query<Map<String, dynamic>> query,
    void Function(QuerySnapshot<Map<String, dynamic>>) receive,
  ) {
    final key = 'query${_query++}';
    void receiveSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
      try {
        receive(snapshot);
      } catch (e) {
        _onError(key, e);
        return;
      }
      _loaded.add(key);
      _cache[key] = snapshot.metadata.isFromCache;
      _errors.remove(key);
      notifyListeners();
    }

    _refreshers.add(
      () => _refresh(key, () async {
        receiveSnapshot(
          await query.get(const GetOptions(source: Source.server)),
        );
      }),
    );
    _subscriptions.add(
      query
          .snapshots(includeMetadataChanges: true)
          .listen(receiveSnapshot, onError: (Object e) => _onError(key, e)),
    );
  }

  Future<void> _refresh(String key, Future<void> Function() load) async {
    try {
      await load().timeout(const Duration(seconds: 12));
    } catch (error) {
      _onError(key, error);
    }
  }

  @override
  Future<void> refresh() async {
    await Future.wait(_refreshers.map((load) => load()));
  }

  void _onError(String source, Object e) {
    _errors[source] = friendlyError(e);
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  bool get isRemote => true;
  @override
  bool get loading => _loaded.length < 4 && _errors.isEmpty;
  @override
  String? get error => _errors.values.firstOrNull;
  @override
  bool get fromCache => _cache.values.any((cached) => cached);
  @override
  bool get storageRecovered => false;
  @override
  List<Doctor> get doctors => List.unmodifiable(_doctors);
  @override
  List<Hospital> get hospitals => List.unmodifiable(
    _hospitals.map(
      (h) => Hospital(
        h.id,
        h.name,
        h.area,
        h.description,
        h.specialties.isNotEmpty
            ? h.specialties
            : _doctors
                  .where((d) => d.hospitalId == h.id && d.active)
                  .map((d) => d.specialty)
                  .toSet()
                  .toList(),
        latitude: h.latitude,
        longitude: h.longitude,
        phone: h.phone,
        hours: h.hours,
        facilities: h.facilities,
      ),
    ),
  );
  @override
  List<Appointment> get appointments => List.unmodifiable(_appointments);
  @override
  PatientProfile get profile => _profile;
  static Appointment parseAppointment(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final a = document.data()!;
    final lifecycle = AppointmentLifecycle.values.byName(a['status'] as String);
    final start = pakistanTime((a['startsAt'] as Timestamp).toDate());
    return Appointment(
      id: document.id,
      doctorId: a['doctorId'] as String,
      doctorName: a['doctorName'] as String? ?? '',
      date: start,
      slot: DateFormat('hh:mm a').format(start),
      reason: a['reason'] as String? ?? '',
      status: lifecycle == AppointmentLifecycle.completed
          ? AppointmentStatus.completed
          : [
              AppointmentLifecycle.cancelled,
              AppointmentLifecycle.no_show,
            ].contains(lifecycle)
          ? AppointmentStatus.cancelled
          : AppointmentStatus.upcoming,
      lifecycle: lifecycle,
      slotId: a['slotId'] as String,
      hospitalId: a['hospitalId'] as String,
      patientId: a['patientId'] as String,
      patientName: a['patientName'] as String? ?? 'Patient',
      sessionId: a['sessionId'] as String,
      queueToken: (a['queueToken'] as num?)?.toInt(),
      fee: (a['consultationFee'] as num).toInt(),
      currency: a['currency'] as String? ?? 'PKR',
      departmentId: a['departmentId'] as String? ?? '',
      checkedInAt: (a['checkedInAt'] as Timestamp?)?.toDate(),
      startedAt: (a['startedAt'] as Timestamp?)?.toDate(),
      completedAt: (a['completedAt'] as Timestamp?)?.toDate(),
      startsAt: (a['startsAt'] as Timestamp).toDate(),
      endsAt: (a['endsAt'] as Timestamp).toDate(),
      followUpAt: (a['followUpAt'] as Timestamp?)?.toDate(),
      followUpDays: (a['followUpDays'] as num?)?.toInt(),
    );
  }

  Future<void> _refreshOne(String id) async {
    final snapshot = await FirebaseFirestore.instance
        .doc('appointments/$id')
        .get(const GetOptions(source: Source.server));
    if (snapshot.exists) {
      _appointments = [
        ..._appointments.where((a) => a.id != id),
        parseAppointment(snapshot),
      ];
      notifyListeners();
    }
  }

  @override
  Future<void> book(Appointment a) async {
    if (Environment.firestorePatientBackend) {
      await SparkPatientService().book(
        requestId: a.id,
        slotId: a.slotId,
        reason: a.reason,
      );
    } else {
      await FirebaseFunctions.instance.httpsCallable('bookAppointment').call({
        'requestId': a.id,
        'slotId': a.slotId,
        'reason': a.reason,
      });
    }
    await _refreshOne(a.id);
  }

  @override
  Future<void> cancel(String id) async {
    if (Environment.firestorePatientBackend) {
      if (session.role == UserRole.admin) {
        await SparkHospitalService().call('changeAppointment', {
          'appointmentId': id,
          'action': 'cancel',
        });
      } else {
        await SparkPatientService().change(id);
      }
    } else {
      await FirebaseFunctions.instance.httpsCallable('changeAppointment').call({
        'appointmentId': id,
        'action': 'cancel',
      });
    }
    await _refreshOne(id);
  }

  @override
  Future<void> reschedule(
    String id,
    DateTime date,
    String slot, {
    String? slotId,
  }) async {
    if (Environment.firestorePatientBackend) {
      if (slotId == null) {
        throw StateError('Choose an available appointment time.');
      }
      if (session.role == UserRole.admin) {
        await SparkHospitalService().call('changeAppointment', {
          'appointmentId': id,
          'action': 'reschedule',
          'newSlotId': slotId,
        });
      } else {
        await SparkPatientService().change(id, newSlotId: slotId);
      }
    } else {
      await FirebaseFunctions.instance.httpsCallable('changeAppointment').call({
        'appointmentId': id,
        'action': 'reschedule',
        'newSlotId': slotId,
      });
    }
    await _refreshOne(id);
  }

  @override
  Future<void> updateProfile(PatientProfile profile) async {
    await FirebaseFirestore.instance
        .doc('users/${session.uid}')
        .update({
          ...profile.toJson(),
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .timeout(const Duration(seconds: 12));
    _profile = profile;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    super.dispose();
  }
}
