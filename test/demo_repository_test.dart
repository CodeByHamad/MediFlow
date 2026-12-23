import 'package:flutter_test/flutter_test.dart';
import 'package:mediflow/features/patient/data/demo_repository.dart';
import 'package:mediflow/features/patient/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Appointment visit(
    String id, {
    String doctorId = 'd2',
    String slot = '09:00 AM',
    String reason = 'Routine consultation',
    DateTime? date,
  }) => Appointment(
    id: id,
    doctorId: doctorId,
    date: date ?? DateTime.now().add(const Duration(days: 2)),
    slot: slot,
    reason: reason,
  );
  test(
    'booking blocks local duplicate reservations; cancellation releases slot',
    () async {
      final repo = DemoRepository.memory();
      await repo.book(visit('first'));
      await expectLater(repo.book(visit('duplicate')), throwsStateError);
      await repo.cancel('first');
      expect(
        repo.appointments.firstWhere((a) => a.id == 'first').status,
        AppointmentStatus.cancelled,
      );
      await repo.book(visit('replacement'));
      expect(repo.appointments.last.id, 'replacement');
    },
  );
  test(
    'concurrent local booking attempts cannot reserve the same slot',
    () async {
      final repo = DemoRepository.memory();
      final first = repo.book(visit('first'));
      final second = repo.book(visit('second'));
      await expectLater(second, throwsStateError);
      await first;
      expect(repo.appointments.where((a) => a.doctorId == 'd2').length, 1);
    },
  );
  test('rejects invalid doctor, time, reason and past date', () async {
    final repo = DemoRepository.memory();
    for (final a in [
      visit('a', doctorId: 'unknown'),
      visit('b', slot: 'midnight'),
      visit('c', reason: ''),
      visit('d', date: DateTime(2020)),
      visit('e', date: DateTime.now().add(const Duration(days: 30))),
    ]) {
      await expectLater(repo.book(a), throwsArgumentError);
    }
  });
  test('bookings and preferences survive repository reload', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = await DemoRepository.load();
    await repo.book(visit('persisted'));
    await repo.updateProfile(
      const PatientProfile(name: 'Taylor Demo', darkMode: true),
    );
    final reloaded = await DemoRepository.load();
    expect(reloaded.appointments.last.id, 'persisted');
    expect(reloaded.profile.name, 'Taylor Demo');
    expect(reloaded.profile.darkMode, isTrue);
  });
  test('corrupt stored data recovers into a labeled fresh demo', () async {
    SharedPreferences.setMockInitialValues({
      'mediflow.demo.appointments.v1': '{bad json',
    });
    final repo = await DemoRepository.load();
    expect(repo.storageRecovered, isTrue);
    expect(repo.appointments, isNotEmpty);
  });
}
