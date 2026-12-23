import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/app_session.dart';

import '../../../app/shell.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import 'auth_controller.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.mode = 'login', this.role = 'patient'});
  final String mode, role;
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  final hospitalName = TextEditingController(), area = TextEditingController();
  String? hospitalId;
  UserRole get accountRole => widget.role == 'hospital'
      ? UserRole.admin
      : widget.role == 'doctor'
      ? UserRole.doctor
      : UserRole.patient;
  String get roleLabel => widget.role == 'hospital'
      ? 'hospital'
      : widget.role == 'doctor'
      ? 'doctor'
      : 'patient';
  bool busy = false, obscure = true;
  String? error, success;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    hospitalName.dispose();
    area.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate() || busy) {
      return;
    }
    // Auth can redirect away from this screen before profile/email setup ends.
    // Keep the notifier so completion still refreshes the session after disposal.
    final revision = ref.read(authRevisionProvider.notifier);
    setState(() {
      busy = true;
      error = null;
      success = null;
    });
    try {
      if (!Environment.remote) {
        throw StateError('Start a connected build to sign in.');
      }
      switch (widget.mode) {
        case 'register':
          await AuthService.register(
            name.text,
            email.text,
            password.text,
            role: accountRole,
            hospitalName: hospitalName.text,
            area: area.text,
            hospitalId: hospitalId,
          );
          if (mounted) {
            context.go('/login?role=${widget.role}');
            showFeedback(context, 'Account created. Sign in to continue.');
          }
          return;
        case 'reset':
          await AuthService.reset(email.text);
          if (mounted) {
            setState(
              () => success = Environment.emulator
                  ? 'If an account exists, a reset link is available in the Auth Emulator logs. No real email is sent.'
                  : 'If an account exists, a password reset email has been requested. Check your inbox and spam folder.',
            );
          }
        default:
          await AuthService.signIn(email.text, password.text);
      }
      if (widget.mode != 'reset') {
        revision.refresh();
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = friendlyError(e));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final register = widget.mode == 'register', reset = widget.mode == 'reset';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandMark(),
                  const SizedBox(height: 38),
                  Tag(Environment.label),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: busy ? null : () => context.go('/welcome'),
                      icon: const Icon(CupertinoIcons.arrow_left, size: 14),
                      label: Text(
                        'Change role · ${roleLabel[0].toUpperCase()}${roleLabel.substring(1)}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    reset
                        ? 'A fresh start.'
                        : register
                        ? widget.role == 'hospital'
                              ? 'Your hospital.\nConnected care.'
                              : 'Good care starts here.'
                        : widget.role == 'hospital'
                        ? 'Welcome back,\ncare team.'
                        : 'Welcome back.',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    reset
                        ? 'We’ll help you reset your password.'
                        : register
                        ? widget.role == 'hospital'
                              ? 'Register your hospital with its own email and a private workspace for your team.'
                              : widget.role == 'doctor'
                              ? 'Create your account and request access to your hospital.'
                              : 'Create your patient account and keep your care organized.'
                        : 'Your care, your appointments, and a little more peace of mind.',
                  ),
                  const SizedBox(height: 30),
                  Surface(
                    child: Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (register && widget.role == 'hospital') ...[
                            TextFormField(
                              controller: hospitalName,
                              maxLength: 100,
                              decoration: const InputDecoration(
                                labelText: 'Hospital name',
                              ),
                              validator: (v) => v == null || v.trim().length < 3
                                  ? 'Enter your hospital name.'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: area,
                              maxLength: 160,
                              decoration: const InputDecoration(
                                labelText: 'Hospital location',
                                hintText: 'Area, city',
                              ),
                              validator: (v) => v == null || v.trim().length < 3
                                  ? 'Enter the hospital location.'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (register && widget.role == 'doctor') ...[
                            if (!Environment.remote)
                              const Text(
                                'Hospital selection is available in the connected app.',
                              )
                            else
                              ref
                                  .watch(registrationHospitalsProvider)
                                  .when(
                                    loading: () =>
                                        const LinearProgressIndicator(),
                                    error: (_, _) => const Text(
                                      'Could not load hospitals. Check your connection.',
                                    ),
                                    data: (snapshot) =>
                                        DropdownButtonFormField<String>(
                                          initialValue: hospitalId,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Your hospital',
                                          ),
                                          items: snapshot.docs
                                              .where(
                                                (d) =>
                                                    d.data()['active'] ==
                                                        true &&
                                                    d.data()['ownerUid']
                                                        is String,
                                              )
                                              .map(
                                                (d) => DropdownMenuItem(
                                                  value: d.id,
                                                  child: Text(
                                                    d.data()['name'] as String,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: busy
                                              ? null
                                              : (v) => setState(
                                                  () => hospitalId = v,
                                                ),
                                          validator: (v) => v == null
                                              ? 'Choose your hospital.'
                                              : null,
                                        ),
                                  ),
                            const SizedBox(height: 16),
                          ],
                          if (register) ...[
                            TextFormField(
                              controller: name,
                              maxLength: 60,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Full name',
                                prefixIcon: Icon(CupertinoIcons.person),
                              ),
                              validator: (v) => (v?.trim().length ?? 0) < 2
                                  ? 'Enter your full name.'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(CupertinoIcons.mail),
                            ),
                            validator: (v) =>
                                !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                    .hasMatch(v?.trim() ?? '')
                                ? 'Enter a valid email address.'
                                : null,
                          ),
                          if (!reset) ...[
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: password,
                              obscureText: obscure,
                              autofillHints: [
                                register
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(CupertinoIcons.lock),
                                suffixIcon: IconButton(
                                  onPressed: () =>
                                      setState(() => obscure = !obscure),
                                  icon: Icon(
                                    obscure
                                        ? CupertinoIcons.eye
                                        : CupertinoIcons.eye_slash,
                                  ),
                                  tooltip: 'Show or hide password',
                                ),
                              ),
                              validator: (v) =>
                                  (v?.length ?? 0) < (register ? 8 : 1)
                                  ? register
                                        ? 'Use at least 8 characters.'
                                        : 'Enter your password.'
                                  : null,
                            ),
                          ],
                          if (error != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          if (success != null) ...[
                            const SizedBox(height: 16),
                            Text(success!),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: busy ? null : submit,
                            child: busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    reset
                                        ? 'Send reset email'
                                        : register
                                        ? 'Create $roleLabel account'
                                        : 'Sign in',
                                  ),
                          ),
                          if (!reset)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => context.go(
                                      '/reset-password?role=${widget.role}',
                                    ),
                              child: const Text('Forgot password?'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: TextButton(
                      onPressed: busy
                          ? null
                          : () => context.go(
                              '${register || reset ? '/login' : '/register'}?role=${widget.role}',
                            ),
                      child: Text(
                        register || reset
                            ? 'Back to sign in'
                            : 'New here? Create an account',
                      ),
                    ),
                  ),
                  if (Environment.emulator)
                    const Text(
                      'Emulator accounts: patient1@mediflow.test · doctor1@mediflow.test · admin1@mediflow.test\nPassword: MediFlow123!\nAll emulator data is fictional.',
                      style: TextStyle(fontSize: 11, height: 1.8),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SessionGateScreen extends ConsumerStatefulWidget {
  const SessionGateScreen({super.key, required this.mode});
  final String mode;
  @override
  ConsumerState<SessionGateScreen> createState() => _SessionGateScreenState();
}

class _SessionGateScreenState extends ConsumerState<SessionGateScreen> {
  bool busy = false;
  String? message;
  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) {
        setState(
          () =>
              message = 'Done. Follow the verification link, then check again.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => message = friendlyError(e));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).asData?.value;
    final verify = widget.mode == 'verify';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Surface(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandMark(),
                    const SizedBox(height: 30),
                    IconTile(
                      verify
                          ? CupertinoIcons.mail
                          : CupertinoIcons.person_crop_circle_badge_exclam,
                      size: 64,
                    ),
                    const SizedBox(height: 22),
                    Text(
                      verify
                          ? 'Check your inbox.'
                          : widget.mode == 'complete'
                          ? 'Finish your profile.'
                          : session?.role == UserRole.doctor &&
                                session?.active == false
                          ? 'Waiting for approval'
                          : 'Account unavailable',
                      style: Theme.of(context).textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      verify
                          ? Environment.emulator
                                ? 'Verify ${session?.email ?? 'your email'} to continue. No real email is sent in emulator mode; open the link in the Auth Emulator logs.'
                                : 'We sent a verification link to ${session?.email ?? 'your email'}. Open it to continue. Check your spam folder if it has not arrived.'
                          : widget.mode == 'complete'
                          ? Environment.firestorePatientBackend
                                ? 'Your registration was interrupted. Choose your role and register again with the same email and password to complete setup.'
                                : 'Save your patient profile to finish registration.'
                          : session?.role == UserRole.doctor &&
                                session?.active == false
                          ? 'Your hospital administrator will review your request. You can sign in after your doctor profile is approved.'
                          : 'This account is inactive or could not be loaded. Contact your hospital administrator.',
                      textAlign: TextAlign.center,
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 16),
                      Text(message!, textAlign: TextAlign.center),
                    ],
                    const SizedBox(height: 24),
                    if (verify) ...[
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () => ref
                                  .read(authRevisionProvider.notifier)
                                  .refresh(),
                        child: const Text('I’ve verified my email'),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => run(AuthService.verify),
                        child: const Text('Resend verification'),
                      ),
                    ] else if (widget.mode == 'complete')
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                if (Environment.firestorePatientBackend) {
                                  await AuthService.signOut();
                                  if (context.mounted) {
                                    context.go('/welcome');
                                    showFeedback(
                                      context,
                                      'Choose your role and register again with the same email and password to finish setup.',
                                    );
                                  }
                                  return;
                                }
                                await AuthService.completeProfile(
                                  session?.name ?? 'Patient',
                                );
                                ref
                                    .read(authRevisionProvider.notifier)
                                    .refresh();
                              }),
                        child: Text(
                          Environment.firestorePatientBackend
                              ? 'Finish registration'
                              : 'Complete patient profile',
                        ),
                      ),
                    if (widget.mode == 'error' ||
                        (session?.role == UserRole.doctor &&
                            session?.active == false))
                      FilledButton(
                        onPressed: () =>
                            ref.read(authRevisionProvider.notifier).refresh(),
                        child: Text(
                          widget.mode == 'error'
                              ? 'Retry connection'
                              : 'Check approval status',
                        ),
                      ),
                    TextButton(
                      onPressed: busy ? null : () => run(AuthService.signOut),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
