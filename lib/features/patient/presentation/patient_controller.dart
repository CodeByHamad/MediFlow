import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../authentication/presentation/auth_controller.dart';
import '../data/demo_repository.dart';
import '../data/firestore_repository.dart';

import '../domain/models.dart';
import '../domain/patient_repository.dart';

final demoRepositoryProvider = Provider<PatientRepository>(
  (ref) => DemoRepository.memory(),
);
final patientRepositoryProvider = Provider<PatientRepository>((ref) {
  ref.watch(
    sessionProvider.select((value) => value.asData?.value?.repositoryKey),
  );
  final session = ref.read(sessionProvider).asData?.value;
  if (session == null ||
      session.demo ||
      session.needsVerification ||
      !session.active) {
    return ref.watch(demoRepositoryProvider);
  }
  final repository = FirestorePatientRepository(session);
  ref.onDispose(repository.dispose);
  return repository;
});
final patientControllerProvider = NotifierProvider<PatientController, int>(
  PatientController.new,
);

final darkModeProvider = Provider<bool>((ref) {
  ref.watch(patientControllerProvider);
  return ref.read(patientRepositoryProvider).profile.darkMode;
});

class PatientController extends Notifier<int> {
  final Map<String, String> _pendingReservations = {};
  PatientRepository get repository => ref.read(patientRepositoryProvider);
  @override
  int build() {
    final repo = ref.watch(patientRepositoryProvider);
    _pendingReservations.clear();
    if (repo is Listenable) {
      final observable = repo as Listenable;
      void changed() {
        state++;
      }

      observable.addListener(changed);
      ref.onDispose(() => observable.removeListener(changed));
    }
    return 0;
  }

  Future<Appointment> book({
    required String doctorId,
    required DateTime date,
    required String slot,
    required String reason,
    String? slotId,
  }) async {
    final requestKey =
        '${slotId ?? ''}|$doctorId|${date.toIso8601String()}|$slot|${reason.trim()}';
    final appointment = Appointment(
      id: repository.isRemote
          ? _pendingReservations.putIfAbsent(
              requestKey,
              () => FirebaseFirestore.instance
                  .collection('appointments')
                  .doc()
                  .id,
            )
          : 'demo-${DateTime.now().microsecondsSinceEpoch}',
      doctorId: doctorId,
      date: date,
      slot: slot,
      reason: reason.trim(),
      slotId: slotId ?? '',
    );
    await repository.book(appointment);
    _pendingReservations.remove(requestKey);
    state++;
    return appointment;
  }

  Future<void> cancel(String id) async {
    await repository.cancel(id);
    state++;
  }

  Future<void> refresh() async {
    await repository.refresh();
    state++;
  }

  Future<void> reschedule(
    String id,
    DateTime date,
    String slot, {
    String? slotId,
  }) async {
    await repository.reschedule(id, date, slot, slotId: slotId);
    state++;
  }

  Future<void> updateProfile(PatientProfile profile) async {
    await repository.updateProfile(profile);
    state++;
  }
}
