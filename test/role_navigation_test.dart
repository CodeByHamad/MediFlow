import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediflow/app/app.dart';
import 'package:mediflow/features/authentication/domain/app_session.dart';

void main() {
  AppSession account(
    UserRole role, {
    bool verified = true,
    bool active = true,
    bool complete = true,
    bool verificationRequired = true,
    String? hospital = 'h1',
    String? doctor = 'd1',
  }) => AppSession(
    uid: 'test',
    email: 'test@mediflow.test',
    name: 'Test Account',
    role: role,
    verified: verified,
    active: active,
    profileComplete: complete,
    verificationRequired: verificationRequired,
    hospitalId: hospital,
    doctorId: doctor,
  );
  test('authentication gates deep links and email verification', () {
    expect(sessionRedirect(const AsyncLoading(), '/staff'), '/loading');
    expect(sessionRedirect(const AsyncData(null), '/book/d1'), '/welcome');
    expect(sessionRedirect(const AsyncData(null), '/login'), isNull);
    expect(
      sessionRedirect(
        AsyncData(account(UserRole.patient, verified: false)),
        '/',
      ),
      '/verify-email',
    );
    expect(
      sessionRedirect(
        AsyncData(account(UserRole.patient, complete: false)),
        '/',
      ),
      '/complete-profile',
    );
  });
  test('patients cannot navigate into staff workspaces', () {
    for (final path in [
      '/staff',
      '/staff/doctors',
      '/staff/more',
      '/staff/check-in',
      '/staff/walk-in',
    ]) {
      expect(sessionRedirect(AsyncData(account(UserRole.patient)), path), '/');
    }
  });
  test(
    'cloud patients go from login or verification directly to dashboard',
    () {
      final patient = account(
        UserRole.patient,
        verified: false,
        verificationRequired: false,
      );
      for (final path in ['/login', '/register', '/verify-email']) {
        expect(sessionRedirect(AsyncData(patient), path), '/');
      }
      expect(sessionRedirect(AsyncData(patient), '/book/d1'), isNull);
      expect(sessionRedirect(AsyncData(patient), '/staff'), '/');
      expect(
        sessionRedirect(
          AsyncData(
            account(
              UserRole.patient,
              verified: false,
              verificationRequired: false,
              active: false,
            ),
          ),
          '/',
        ),
        '/account-unavailable',
      );
      expect(
        sessionRedirect(
          AsyncData(
            account(
              UserRole.patient,
              verified: false,
              verificationRequired: false,
              complete: false,
            ),
          ),
          '/',
        ),
        '/complete-profile',
      );
    },
  );
  test('staff verification remains enforced when enabled for the backend', () {
    for (final role in [UserRole.doctor, UserRole.admin]) {
      expect(
        sessionRedirect(
          AsyncData(account(role, verified: false, verificationRequired: true)),
          '/staff',
        ),
        '/verify-email',
      );
    }
  });
  test('doctor routes exclude hospital administration', () {
    final session = AsyncData<AppSession?>(account(UserRole.doctor));
    expect(sessionRedirect(session, '/'), '/staff');
    for (final path in [
      '/staff/doctors',
      '/staff/departments',
      '/staff/hospital',
      '/staff/check-in',
      '/staff/analytics',
      '/staff/walk-in',
    ]) {
      expect(sessionRedirect(session, path), '/staff');
    }
    for (final path in [
      '/staff/schedule',
      '/staff/queue',
      '/staff/appointments',
    ]) {
      expect(sessionRedirect(session, path), isNull);
    }
  });
  test('inactive and unassigned staff are blocked', () {
    expect(
      sessionRedirect(
        AsyncData(account(UserRole.admin, active: false)),
        '/staff',
      ),
      '/account-unavailable',
    );
    expect(
      sessionRedirect(
        AsyncData(account(UserRole.admin, hospital: null)),
        '/staff',
      ),
      '/account-unavailable',
    );
    expect(
      sessionRedirect(
        AsyncData(account(UserRole.doctor, doctor: null)),
        '/staff',
      ),
      '/account-unavailable',
    );
  });
}
