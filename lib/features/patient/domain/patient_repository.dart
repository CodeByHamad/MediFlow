import 'models.dart';

abstract class PatientRepository {
  bool get isRemote => false;
  bool get loading => false;
  String? get error => null;
  bool get fromCache => false;
  List<Doctor> get doctors;
  List<Hospital> get hospitals;
  List<Appointment> get appointments;
  PatientProfile get profile;
  bool get storageRecovered;
  Future<void> refresh() async {}
  Future<void> book(Appointment appointment);
  Future<void> cancel(String id);
  Future<void> updateProfile(PatientProfile profile);
  Future<void> reschedule(
    String id,
    DateTime date,
    String slot, {
    String? slotId,
  });
}

extension AppointmentCatalog on PatientRepository {
  Doctor doctorFor(Appointment visit) =>
      doctors.where((doctor) => doctor.id == visit.doctorId).firstOrNull ??
      Doctor(
        id: visit.doctorId,
        name: visit.doctorName.isEmpty
            ? 'Doctor unavailable'
            : visit.doctorName,
        specialty: 'Profile no longer listed',
        hospitalId: visit.hospitalId,
        hospital:
            hospitals
                .where((h) => h.id == visit.hospitalId)
                .firstOrNull
                ?.name ??
            'Hospital unavailable',
        fee: visit.fee,
        rating: 0,
        experience: 0,
        image: '',
        color: 0xFFE6EFEB,
        bio: '',
        active: false,
        currency: visit.currency,
      );
}
