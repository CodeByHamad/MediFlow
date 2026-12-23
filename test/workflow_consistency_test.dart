import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediflow/core/services/latest_stream.dart';
import 'package:mediflow/features/patient/domain/models.dart';
import 'package:mediflow/features/patient/data/firestore_repository.dart';

void main() {
  test(
    'account switch ignores delayed results from an earlier account',
    () async {
      final sources = StreamController<Stream<String>>();
      final oldResult = Completer<String>();
      final values = <String>[];
      final subscription = latestStream(sources.stream).listen(values.add);
      sources.add(Stream.fromFuture(oldResult.future));
      await Future<void>.delayed(Duration.zero);
      sources.add(Stream.value('signed out'));
      await Future<void>.delayed(Duration.zero);
      oldResult.complete('old patient');
      await Future<void>.delayed(Duration.zero);
      expect(values, ['signed out']);
      await subscription.cancel();
      await sources.close();
    },
  );

  test(
    'live account changes continue until a new account replaces them',
    () async {
      final sources = StreamController<Stream<String>>();
      final profile = StreamController<String>();
      final values = <String>[];
      final subscription = latestStream(sources.stream).listen(values.add);
      sources.add(profile.stream);
      await Future<void>.delayed(Duration.zero);
      profile.add('pending doctor');
      profile.add('approved doctor');
      await Future<void>.delayed(Duration.zero);
      expect(values, ['pending doctor', 'approved doctor']);
      await subscription.cancel();
      await profile.close();
      await sources.close();
    },
  );

  test('appointment actions respect actual start and end instants', () {
    final now = DateTime.now();
    Appointment visit(DateTime start, DateTime end) => Appointment(
      id: 'a',
      doctorId: 'd',
      date: start,
      slot: '09:00 AM',
      reason: 'Routine visit',
      startsAt: start,
      endsAt: end,
    );
    expect(
      visit(
        now.add(const Duration(hours: 1)),
        now.add(const Duration(hours: 2)),
      ).canChange,
      isTrue,
    );
    final inProgress = visit(
      now.subtract(const Duration(minutes: 10)),
      now.add(const Duration(minutes: 20)),
    );
    expect(inProgress.canChange, isFalse);
    expect(inProgress.canMarkNoShow, isFalse);
    expect(
      visit(
        now.subtract(const Duration(hours: 2)),
        now.subtract(const Duration(hours: 1)),
      ).canMarkNoShow,
      isTrue,
    );
  });

  test(
    'cancellation preserves hospital, patient, fee and clinical metadata',
    () {
      final original = Appointment(
        id: 'a',
        doctorId: 'd',
        date: DateTime(2027),
        slot: '10:00 AM',
        reason: 'Routine visit',
        hospitalId: 'h',
        patientId: 'p',
        patientName: 'Patient',
        slotId: 's',
        sessionId: 'q',
        fee: 2500,
        startsAt: DateTime.utc(2027),
        endsAt: DateTime.utc(2027, 1, 1, 0, 30),
      );
      final cancelled = original.cancelled();
      expect(cancelled.lifecycle, AppointmentLifecycle.cancelled);
      expect(cancelled.hospitalId, 'h');
      expect(cancelled.patientId, 'p');
      expect(cancelled.fee, 2500);
      expect(cancelled.startsAt, original.startsAt);
      expect(cancelled.slotId, 's');
    },
  );

  test(
    'hospital date crosses midnight at UTC+5 independent of device zone',
    () {
      expect(
        dateKey(pakistanTime(DateTime.utc(2026, 12, 20, 20))),
        '2026-12-21',
      );
      expect(
        dateKey(pakistanTime(DateTime.utc(2026, 12, 20, 18))),
        '2026-12-20',
      );
    },
  );
}
