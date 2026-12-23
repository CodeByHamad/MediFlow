import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediflow/app/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediflow/core/services/latest_stream.dart';
import 'package:mediflow/features/authentication/domain/app_session.dart';

void main() {
  AppSession account(
    Map<String, dynamic>? profile, {
    bool profileRoles = true,
    Map<String, dynamic>? claims,
  }) => AppSession.fromAccount(
    uid: 'owner',
    email: 'owner@example.test',
    verified: false,
    profileRoles: profileRoles,
    profile: profile,
    claims: claims,
  );
  for (final role in UserRole.values) {
    test(
      '${role.name} login uses its protected profile and correct dashboard',
      () {
        final session = account({
          'name': 'Account owner',
          'role': role.name,
          'active': true,
          'hospitalId': 'hospital',
          'doctorId': 'doctor',
        });
        expect(session.role, role);
        expect(session.needsVerification, isFalse);
        expect(
          sessionRedirect(AsyncData(session), '/login'),
          role == UserRole.patient ? '/' : '/staff',
        );
      },
    );
  }
  test('pending and deactivated doctors remain blocked', () {
    final session = account({
      'role': 'doctor',
      'active': false,
      'hospitalId': 'hospital',
      'doctorId': 'doctor',
    });
    expect(
      sessionRedirect(AsyncData(session), '/staff'),
      '/account-unavailable',
    );
  });
  test('missing role profiles recover registration without assuming an active account', () {
    final session = account(null);
    expect(session.active, isFalse);
    expect(sessionRedirect(AsyncData(session), '/'), '/complete-profile');
  });
  test('unknown roles fail closed rather than opening a patient dashboard', () {
    final session = account({'role': 'superadmin', 'active': true});
    expect(sessionRedirect(AsyncData(session), '/'), '/account-unavailable');
  });
  test('blank clinic and doctor identifiers cannot grant staff access', () {
    final session = account({
      'role': 'doctor',
      'active': true,
      'hospitalId': ' ',
      'doctorId': '',
    });
    expect(session.hospitalId, isNull);
    expect(session.doctorId, isNull);
    expect(
      sessionRedirect(AsyncData(session), '/staff'),
      '/account-unavailable',
    );
  });
  test('Spark protected profiles take precedence over stale role claims', () {
    final session = account(
      {'role': 'patient', 'active': true},
      claims: {'role': 'admin', 'hospitalId': 'other'},
    );
    expect(session.role, UserRole.patient);
    expect(session.hospitalId, isNull);
    expect(sessionRedirect(AsyncData(session), '/staff'), '/');
  });
  test(
    'Functions staff roles still require trusted claims and email verification',
    () {
      final untrusted = account({
        'role': 'admin',
        'active': true,
        'hospitalId': 'hospital',
      }, profileRoles: false);
      expect(untrusted.active, isFalse);
      final trusted = account(
        {'role': 'admin', 'active': true},
        profileRoles: false,
        claims: {'role': 'admin', 'hospitalId': 'hospital'},
      );
      expect(trusted.role, UserRole.admin);
      expect(sessionRedirect(AsyncData(trusted), '/staff'), '/verify-email');
    },
  );
  test('legacy patients can use the established default patient role', () {
    final session = account({
      'role': 'patient',
      'active': true,
    }, profileRoles: false);
    expect(session.active, isTrue);
    expect(session.needsVerification, isTrue);
  });
  test('initial account timeout reports an error and can recover', () async {
    final source = StreamController<String>();
    final values = <String>[];
    final errors = <Object>[];
    final timedOut = Completer<void>();
    final recovered = Completer<void>();
    final subscription =
        initialDataTimeout(
          source.stream,
          const Duration(milliseconds: 10),
        ).listen(
          (value) {
            values.add(value);
            recovered.complete();
          },
          onError: (Object error) {
            errors.add(error);
            timedOut.complete();
          },
        );
    await timedOut.future.timeout(const Duration(seconds: 5));
    expect(errors.single, isA<TimeoutException>());
    source.add('reconnected');
    await recovered.future.timeout(const Duration(seconds: 5));
    expect(values, ['reconnected']);
    await subscription.cancel().timeout(const Duration(seconds: 5));
    await source.close().timeout(const Duration(seconds: 5));
  });
  test(
    'an idle live profile does not time out after initial loading',
    () async {
      final source = StreamController<String>();
      final errors = <Object>[];
      final initial = Completer<void>();
      final subscription = initialDataTimeout(
        source.stream,
        const Duration(milliseconds: 10),
      ).listen((_) => initial.complete(), onError: errors.add);
      source.add('cached profile');
      await initial.future.timeout(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(errors, isEmpty);
      await subscription.cancel().timeout(const Duration(seconds: 5));
      await source.close().timeout(const Duration(seconds: 5));
    },
  );
}
