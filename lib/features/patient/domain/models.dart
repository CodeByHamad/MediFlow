// Firestore lifecycle wire values intentionally use snake_case.
// ignore_for_file: constant_identifier_names
enum AppointmentStatus { upcoming, completed, cancelled }

enum AppointmentLifecycle {
  confirmed,
  checked_in,
  waiting,
  in_consultation,
  completed,
  cancelled,
  no_show,
}

class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.hospitalId,
    required this.hospital,
    required this.fee,
    required this.rating,
    required this.experience,
    required this.image,
    required this.color,
    required this.bio,
    this.qualifications = '',
    this.active = true,
    this.currency = 'PKR',
    this.consultationMinutes = 30,
  });
  final String id, name, specialty, hospitalId, hospital, image, bio;
  final int fee, experience, color;
  final double rating;
  final bool active;
  final String qualifications;
  final String currency;
  final int consultationMinutes;
}

class Hospital {
  const Hospital(
    this.id,
    this.name,
    this.area,
    this.description,
    this.specialties, {
    this.latitude,
    this.longitude,
    this.phone = '',
    this.hours = '',
    this.facilities = const [],
  });
  final String id, name, area, description;
  final List<String> specialties;
  final double? latitude, longitude;
  final String phone, hours;
  final List<String> facilities;
}

class Appointment {
  const Appointment({
    required this.id,
    required this.doctorId,
    required this.date,
    required this.slot,
    required this.reason,
    this.status = AppointmentStatus.upcoming,
    this.lifecycle = AppointmentLifecycle.confirmed,
    this.slotId = '',
    this.hospitalId = '',
    this.patientId = '',
    this.patientName = '',
    this.sessionId = '',
    this.queueToken,
    this.fee = 0,
    this.departmentId = '',
    this.checkedInAt,
    this.startedAt,
    this.completedAt,
    this.currency = 'PKR',
    this.startsAt,
    this.endsAt,
    this.followUpAt,
    this.followUpDays,
    this.doctorName = '',
  });
  final String id, doctorId, slot, reason;
  final DateTime date;
  final AppointmentStatus status;
  final AppointmentLifecycle lifecycle;
  final String slotId, hospitalId, patientId, patientName, sessionId, currency;
  final int? queueToken;
  final int fee;
  final String departmentId;
  final DateTime? checkedInAt, startedAt, completedAt;
  final DateTime? startsAt, endsAt, followUpAt;
  final int? followUpDays;
  final String doctorName;
  String get statusLabel => overdue
      ? 'Ended'
      : switch (lifecycle) {
          AppointmentLifecycle.confirmed =>
            status == AppointmentStatus.completed
                ? 'Completed'
                : status == AppointmentStatus.cancelled
                ? 'Cancelled'
                : 'Confirmed',
          AppointmentLifecycle.checked_in => 'Your turn',
          AppointmentLifecycle.waiting => 'Waiting',
          AppointmentLifecycle.in_consultation => 'In consultation',
          AppointmentLifecycle.completed => 'Completed',
          AppointmentLifecycle.cancelled => 'Cancelled',
          AppointmentLifecycle.no_show => 'Missed',
        };
  bool get overdue =>
      lifecycle == AppointmentLifecycle.confirmed &&
      endsAt != null &&
      !endsAt!.isAfter(DateTime.now());
  bool get canCheckIn =>
      lifecycle == AppointmentLifecycle.confirmed &&
      startsAt != null &&
      endsAt != null &&
      !DateTime.now().isBefore(
        startsAt!.subtract(const Duration(minutes: 60)),
      ) &&
      !DateTime.now().isAfter(endsAt!.add(const Duration(minutes: 30)));
  bool get canMarkNoShow =>
      lifecycle == AppointmentLifecycle.confirmed &&
      endsAt != null &&
      !endsAt!.isAfter(DateTime.now());
  bool get canChange =>
      status == AppointmentStatus.upcoming &&
      lifecycle == AppointmentLifecycle.confirmed &&
      (startsAt == null || startsAt!.isAfter(DateTime.now()));
  Appointment cancelled() => Appointment(
    id: id,
    doctorId: doctorId,
    date: date,
    slot: slot,
    reason: reason,
    status: AppointmentStatus.cancelled,
    lifecycle: AppointmentLifecycle.cancelled,
    slotId: slotId,
    hospitalId: hospitalId,
    patientId: patientId,
    patientName: patientName,
    sessionId: sessionId,
    queueToken: queueToken,
    fee: fee,
    departmentId: departmentId,
    checkedInAt: checkedInAt,
    startedAt: startedAt,
    completedAt: completedAt,
    startsAt: startsAt,
    endsAt: endsAt,
    currency: currency,
    followUpAt: followUpAt,
    followUpDays: followUpDays,
    doctorName: doctorName,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'doctorId': doctorId,
    'date': date.toIso8601String(),
    'slot': slot,
    'reason': reason,
    'status': status.name,
  };
  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
    id: json['id'] as String,
    doctorId: json['doctorId'] as String,
    date: DateTime.parse(json['date'] as String),
    slot: json['slot'] as String,
    reason: json['reason'] as String,
    status: AppointmentStatus.values.byName(json['status'] as String),
  );
}

class PatientProfile {
  const PatientProfile({
    this.name = 'Your account',
    this.phone = '',
    this.darkMode = false,
    this.notifications = true,
    this.photoUrl = '',
    this.dateOfBirth = '',
    this.gender = '',
    this.emergencyContact = '',
  });
  final String name, phone;
  final bool darkMode, notifications;
  final String photoUrl, dateOfBirth, gender, emergencyContact;
  PatientProfile copyWith({
    String? name,
    String? phone,
    bool? darkMode,
    bool? notifications,
    String? photoUrl,
    String? dateOfBirth,
    String? gender,
    String? emergencyContact,
  }) => PatientProfile(
    name: name ?? this.name,
    phone: phone ?? this.phone,
    darkMode: darkMode ?? this.darkMode,
    notifications: notifications ?? this.notifications,
    photoUrl: photoUrl ?? this.photoUrl,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    gender: gender ?? this.gender,
    emergencyContact: emergencyContact ?? this.emergencyContact,
  );
  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'darkMode': darkMode,
    'notifications': notifications,
    'photoUrl': photoUrl,
    'dateOfBirth': dateOfBirth,
    'gender': gender,
    'emergencyContact': emergencyContact,
  };
  factory PatientProfile.fromJson(Map<String, dynamic> json) => PatientProfile(
    name: json['name'] as String? ?? 'Your account',
    phone: json['phone'] as String? ?? '',
    darkMode: json['darkMode'] as bool? ?? false,
    notifications: json['notifications'] as bool? ?? true,
    photoUrl: json['photoUrl'] as String? ?? '',
    dateOfBirth: json['dateOfBirth'] as String? ?? '',
    gender: json['gender'] as String? ?? '',
    emergencyContact: json['emergencyContact'] as String? ?? '',
  );
}
