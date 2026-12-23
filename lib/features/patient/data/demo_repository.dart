import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';
import '../domain/patient_repository.dart';
import 'demo_catalog.dart' as catalog;

class DemoRepository extends PatientRepository {
  DemoRepository._(
    this._preferences,
    this._appointments,
    this._profile,
    this.storageRecovered,
  );
  final SharedPreferences? _preferences;
  List<Appointment> _appointments;
  PatientProfile _profile;
  @override
  final bool storageRecovered;
  static Future<DemoRepository> load() async {
    SharedPreferences? preferences;
    try {
      preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString('mediflow.demo.appointments.v1');
      final profile = preferences.getString('mediflow.demo.profile.v1');
      return DemoRepository._(
        preferences,
        saved == null
            ? _initial()
            : (jsonDecode(saved) as List)
                  .map(
                    (e) => Appointment.fromJson(
                      Map<String, dynamic>.from(e as Map),
                    ),
                  )
                  .toList(),
        profile == null
            ? const PatientProfile()
            : PatientProfile.fromJson(
                jsonDecode(profile) as Map<String, dynamic>,
              ),
        false,
      );
    } catch (_) {
      return DemoRepository._(
        preferences,
        _initial(),
        const PatientProfile(),
        true,
      );
    }
  }

  factory DemoRepository.memory() =>
      DemoRepository._(null, _initial(), const PatientProfile(), false);
  static List<Appointment> _initial() => [
    Appointment(
      id: 'demo-welcome',
      doctorId: 'd1',
      date: DateTime.now().add(const Duration(days: 1)),
      slot: '10:00 AM',
      reason: 'Routine consultation',
    ),
  ];
  @override
  List<Doctor> get doctors => catalog.doctors;
  @override
  List<Hospital> get hospitals => catalog.hospitals;
  @override
  List<Appointment> get appointments => List.unmodifiable(_appointments);
  @override
  PatientProfile get profile => _profile;
  Future<void> _save(List<Appointment> next) async {
    final success =
        await _preferences?.setString(
          'mediflow.demo.appointments.v1',
          jsonEncode(next.map((a) => a.toJson()).toList()),
        ) ??
        true;
    if (!success) {
      throw StateError(
        'Could not save this demo appointment. Please try again.',
      );
    }
    _appointments = next;
  }

  bool _writing = false;
  @override
  Future<void> reschedule(
    String id,
    DateTime date,
    String slot, {
    String? slotId,
  }) async {
    if (_writing) {
      throw StateError('Another change is being saved. Try again.');
    }
    final current = _appointments.firstWhere((a) => a.id == id);
    if (current.status != AppointmentStatus.upcoming) {
      throw StateError('Only upcoming visits can be rescheduled.');
    }
    final replacement = Appointment(
      id: id,
      doctorId: current.doctorId,
      date: date,
      slot: slot,
      reason: current.reason,
    );
    final original = List<Appointment>.from(_appointments);
    _appointments = _appointments.where((a) => a.id != id).toList();
    try {
      await book(replacement);
    } catch (_) {
      _appointments = original;
      rethrow;
    }
  }

  @override
  Future<void> book(Appointment appointment) async {
    if (_writing) {
      throw StateError('A booking is being saved. Please try again.');
    }
    if (!doctors.any((d) => d.id == appointment.doctorId) ||
        !catalog.timeSlots.contains(appointment.slot)) {
      throw ArgumentError('Select a valid doctor and time.');
    }
    if (appointment.reason.trim().length < 5 ||
        appointment.reason.length > 300) {
      throw ArgumentError('Enter a visit reason between 5 and 300 characters.');
    }
    final day = DateTime(
      appointment.date.year,
      appointment.date.month,
      appointment.date.day,
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (!day.isAfter(today) ||
        day.isAfter(today.add(const Duration(days: 14)))) {
      throw ArgumentError('Choose a date in the next 14 days.');
    }
    final conflict = _appointments.any(
      (a) =>
          a.status == AppointmentStatus.upcoming &&
          a.doctorId == appointment.doctorId &&
          a.slot == appointment.slot &&
          a.date.year == day.year &&
          a.date.month == day.month &&
          a.date.day == day.day,
    );
    if (conflict) {
      throw StateError(
        'This time is already reserved in your demo. Choose another slot.',
      );
    }
    _writing = true;
    try {
      await _save([..._appointments, appointment]);
    } finally {
      _writing = false;
    }
  }

  @override
  Future<void> cancel(String id) async {
    if (_writing) {
      throw StateError('Another change is being saved. Please try again.');
    }
    _writing = true;
    try {
      await _save(
        _appointments.map((a) => a.id == id ? a.cancelled() : a).toList(),
      );
    } finally {
      _writing = false;
    }
  }

  @override
  Future<void> updateProfile(PatientProfile profile) async {
    final success =
        await _preferences?.setString(
          'mediflow.demo.profile.v1',
          jsonEncode(profile.toJson()),
        ) ??
        true;
    if (!success) {
      throw StateError('Could not save preferences. Please try again.');
    }
    _profile = profile;
  }
}
