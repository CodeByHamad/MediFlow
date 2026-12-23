enum UserRole { patient, doctor, admin }

class AppSession {
  factory AppSession.fromAccount({
    required String uid,
    required String email,
    required bool verified,
    required bool profileRoles,
    String? displayName,
    Map<String, dynamic>? profile,
    Map<String, dynamic>? claims,
  }) {
    final data = profile ?? <String, dynamic>{};
    final authority = profileRoles ? data : claims ?? <String, dynamic>{};
    final roleName =
        authority['role'] ??
        (!profileRoles && data['role'] == 'patient' ? 'patient' : null);
    final parsedRole = UserRole.values
        .where((r) => r.name == roleName)
        .firstOrNull;
    String? identifier(dynamic value) =>
        value is String && value.trim().isNotEmpty ? value : null;
    return AppSession(
      uid: uid,
      email: email,
      name: data['name'] as String? ?? displayName ?? 'Your account',
      role: parsedRole ?? UserRole.patient,
      verified: verified,
      active: parsedRole != null && data['active'] == true,
      hospitalId: identifier(authority['hospitalId']),
      doctorId: identifier(authority['doctorId']),
      profileComplete: profile != null,
      verificationRequired: !profileRoles,
    );
  }
  const AppSession({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
    required this.verified,
    required this.active,
    this.hospitalId,
    this.doctorId,
    this.demo = false,
    this.profileComplete = true,
    this.verificationRequired = true,
  });
  const AppSession.demo()
    : uid = 'local-demo',
      email = '',
      name = 'Alex Morgan',
      role = UserRole.patient,
      verified = true,
      active = true,
      hospitalId = null,
      doctorId = null,
      demo = true,
      profileComplete = true,
      verificationRequired = false;
  final String uid, email, name;
  final UserRole role;
  final bool verified, active, demo, profileComplete;
  final bool verificationRequired;
  bool get needsVerification => !verified && verificationRequired;
  final String? hospitalId, doctorId;
  String get home => role == UserRole.patient ? '/' : '/staff';
  Object get accessKey => (
    uid,
    email,
    name,
    role,
    verified,
    active,
    hospitalId,
    doctorId,
    demo,
    profileComplete,
    verificationRequired,
  );
  Object get repositoryKey => (
    uid,
    role,
    active,
    hospitalId,
    doctorId,
    demo,
    profileComplete,
    needsVerification,
  );
}
