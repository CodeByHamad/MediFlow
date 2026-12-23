import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/services/environment.dart';
import '../../../core/services/notification_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../authentication/domain/app_session.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/firebase_bootstrap.dart';
import '../../patient/presentation/patient_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final form = GlobalKey<FormState>();
  late TextEditingController name, phone;
  late TextEditingController emergency;
  String birthday = '', gender = '';
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final profile = ref.read(patientRepositoryProvider).profile;
    name = TextEditingController(text: profile.name);
    phone = TextEditingController(text: profile.phone);
    emergency = TextEditingController(text: profile.emergencyContact);
    birthday = profile.dateOfBirth;
    gender = profile.gender;
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    emergency.dispose();
    super.dispose();
  }

  Future<void> save({
    bool? dark,
    bool? notifications,
    bool fields = false,
  }) async {
    if (saving || (fields && !form.currentState!.validate())) {
      return;
    }
    setState(() => saving = true);
    try {
      final p = ref.read(patientRepositoryProvider).profile;
      await ref
          .read(patientControllerProvider.notifier)
          .updateProfile(
            p.copyWith(
              name: fields ? name.text.trim() : null,
              phone: fields ? phone.text.trim() : null,
              dateOfBirth: fields ? birthday : null,
              gender: fields ? gender : null,
              emergencyContact: fields ? emergency.text.trim() : null,
              darkMode: dark,
              notifications: notifications,
            ),
          );
      if (mounted && fields) {
        showFeedback(
          context,
          ref.read(patientRepositoryProvider).isRemote
              ? 'Profile saved.'
              : 'Demo profile saved.',
        );
      }
    } catch (_) {
      if (mounted) {
        showFeedback(context, 'Could not save changes. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final profile = ref.read(patientRepositoryProvider).profile;
    final remote = ref.read(patientRepositoryProvider).isRemote;
    final session = ref.watch(sessionProvider).asData?.value;
    final patient = session?.role == UserRole.patient;
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageIntro(
                'A space that’s yours.',
                'Your profile and the little preferences that matter.',
              ),
              if (remote && session != null) ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Tag(
                      patient
                          ? 'Patient account'
                          : session.role == UserRole.admin
                          ? 'Hospital administrator'
                          : 'Doctor account',
                    ),
                    Text(
                      session.email,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              Surface(
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          profile.photoUrl.isEmpty
                              ? const IconTile(CupertinoIcons.person, size: 60)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.network(
                                    profile.photoUrl,
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, e, s) => const IconTile(
                                      CupertinoIcons.person,
                                      size: 60,
                                    ),
                                  ),
                                ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.name,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Tag(
                                  remote
                                      ? (ref
                                                .read(sessionProvider)
                                                .asData
                                                ?.value
                                                ?.role
                                                .name ??
                                            'Account')
                                      : 'Demo patient',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      TextFormField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 60,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(CupertinoIcons.person, size: 18),
                        ),
                        validator: (v) => (v?.trim().length ?? 0) < 2
                            ? 'Please enter at least 2 characters.'
                            : null,
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        maxLength: 20,
                        decoration: const InputDecoration(
                          labelText: 'Phone number (optional)',
                          prefixIcon: Icon(CupertinoIcons.phone, size: 18),
                        ),
                        validator: (v) =>
                            v != null &&
                                v.trim().isNotEmpty &&
                                !RegExp(r'^\+?[0-9 ()-]{7,20}$')
                                    .hasMatch(v.trim())
                            ? 'Enter a valid phone number.'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        remote
                            ? Environment.emulator
                                  ? 'Use fictional details in the emulator. Only necessary account information is stored.'
                                  : 'Your profile is saved securely to your account.'
                            : 'Use fictional details. This profile is stored locally for the demo.',
                        style: TextStyle(fontSize: 11),
                      ),
                      if (remote && patient) ...[
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          onPressed: saving
                              ? null
                              : () async {
                                  final chosen = await showDatePicker(
                                    context: context,
                                    initialDate:
                                        DateTime.tryParse(birthday) ??
                                        DateTime(2000),
                                    firstDate: DateTime(1900),
                                    lastDate: DateTime.now(),
                                  );
                                  if (chosen != null) {
                                    setState(
                                      () =>
                                          birthday = DateFormat('yyyy-MM-dd')
                                              .format(chosen),
                                    );
                                  }
                                },
                          icon: const Icon(CupertinoIcons.calendar, size: 18),
                          label: Text(
                            birthday.isEmpty
                                ? 'Date of birth (optional)'
                                : birthday,
                          ),
                        ),
                        const SizedBox(height: 18),
                        DropdownButtonFormField<String>(
                          initialValue: gender,
                          decoration: const InputDecoration(
                            labelText: 'Gender (optional)',
                          ),
                          items: [
                            for (final g in [
                              '',
                              'Prefer not to say',
                              'Female',
                              'Male',
                              'Other',
                            ])
                              DropdownMenuItem(
                                value: g,
                                child: Text(g.isEmpty ? 'Not provided' : g),
                              ),
                          ],
                          onChanged: saving
                              ? null
                              : (v) => setState(() => gender = v!),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: emergency,
                          maxLength: 100,
                          decoration: const InputDecoration(
                            labelText: 'Emergency contact (optional)',
                          ),
                        ),
                        if (Environment.storageAvailable)
                          OutlinedButton.icon(
                            onPressed: saving
                                ? null
                                : () async {
                                    setState(() => saving = true);
                                    try {
                                      final file = await ImagePicker()
                                          .pickImage(
                                            source: ImageSource.gallery,
                                            maxWidth: 1024,
                                            imageQuality: 80,
                                          );
                                      if (file == null) {
                                        return;
                                      }
                                      final bytes = await file.readAsBytes();
                                      if (bytes.length >= 5 * 1024 * 1024 ||
                                          bytes.length < 3 ||
                                          bytes[0] != 255 ||
                                          bytes[1] != 216 ||
                                          bytes[2] != 255) {
                                        throw StateError(
                                          'Choose a JPEG image smaller than 5 MB.',
                                        );
                                      }
                                      final uid = FirebaseAuth
                                          .instance
                                          .currentUser!
                                          .uid;
                                      final target = FirebaseStorage.instance
                                          .ref('avatars/$uid/profile.jpg');
                                      await target.putData(
                                        bytes,
                                        SettableMetadata(
                                          contentType: 'image/jpeg',
                                        ),
                                      );
                                      final url = await target.getDownloadURL();
                                      await FirebaseFirestore.instance
                                          .doc('users/$uid')
                                          .update({
                                            'photoUrl': url,
                                            'updatedAt':
                                                FieldValue.serverTimestamp(),
                                          });
                                      if (context.mounted) {
                                        showFeedback(
                                          context,
                                          'Profile photo updated.',
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        showFeedback(
                                          context,
                                          e is StateError
                                              ? e.message.toString()
                                              : friendlyError(e),
                                        );
                                      }
                                    } finally {
                                      if (mounted) {
                                        setState(() => saving = false);
                                      }
                                    }
                                  },
                            icon: const Icon(CupertinoIcons.camera, size: 18),
                            label: const Text('Update profile photo'),
                          ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: saving ? null : () => save(fields: true),
                        child: Text(saving ? 'Saving…' : 'Save changes'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('Make yourself comfortable'),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const IconTile(CupertinoIcons.moon),
                      title: const Text(
                        'Dark appearance',
                        style: TextStyle(fontSize: 14),
                      ),
                      subtitle: const Text(
                        'A softer view, day or night.',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: profile.darkMode,
                      onChanged: saving ? null : (v) => save(dark: v),
                    ),
                    const Divider(),
                    if (!remote || !Environment.firestorePatientBackend)
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: const IconTile(CupertinoIcons.bell),
                        title: Text(
                          remote
                              ? 'Care update notifications'
                              : 'Demo notification preference',
                          style: TextStyle(fontSize: 14),
                        ),
                        subtitle: Text(
                          remote
                              ? Environment.firestorePatientBackend
                                    ? 'Appointment updates appear in your notification center.'
                                    : 'Controls push delivery. In-app updates remain available.'
                              : 'Saved locally. Push delivery is not connected.',
                          style: TextStyle(fontSize: 11),
                        ),
                        value: profile.notifications,
                        onChanged: saving
                            ? null
                            : (v) => save(notifications: v),
                      ),
                    if (remote && Environment.firestorePatientBackend)
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: IconTile(CupertinoIcons.bell),
                        title: Text('Care updates'),
                        subtitle: Text(
                          'Appointment and queue updates are available in your notification center.',
                        ),
                      ),
                  ],
                ),
              ),
              if (remote) ...[
                const SizedBox(height: 20),
                if (Environment.pushAvailable)
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await NotificationService.enable();
                        if (context.mounted) {
                          showFeedback(
                            context,
                            'Notifications enabled on this device.',
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          showFeedback(
                            context,
                            Environment.emulator
                                ? 'Push delivery needs a real Firebase project. Emulator care updates appear in the notification center.'
                                : friendlyError(e),
                          );
                        }
                      }
                    },
                    icon: const Icon(CupertinoIcons.bell, size: 18),
                    label: const Text('Enable push on this device'),
                  ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: AuthService.signOut,
                  child: const Text('Sign out'),
                ),
              ],
              const SizedBox(height: 24),
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading('About this build'),
                    Text(
                      remote
                          ? 'MediFlow · Connected care workspace'
                          : 'MediFlow · Patient experience preview',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      remote
                          ? Environment.emulator
                                ? 'Connected to Firebase Emulators with fictional hospital and patient data. Authentication, appointments, QR check-in and queues are backed by local Firebase services.'
                                : Environment.sampleCatalog
                                ? 'Connected to Firebase with email/password login, private profiles and synced appointments. The hospital and doctor catalog is fictional, so bookings are for testing and do not reserve real medical care.'
                                : 'Your account, profile and appointments sync securely with Firebase.'
                          : 'This is an interactive development demo with fictional doctors and hospitals. Bookings and profile preferences remain on this device. Authentication, hospital check-in, push notifications, and live queues are not connected.',
                    ),
                    if (FirebaseBootstrap.error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        FirebaseBootstrap.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'Version 1.0.0 · Foundation & patient GUI',
                      style: TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
