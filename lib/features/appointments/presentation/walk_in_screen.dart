import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import '../../patient/data/firestore_repository.dart';
import '../../patient/presentation/patient_controller.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../hospital_admin/presentation/workspace_widgets.dart';

class WalkInScreen extends ConsumerStatefulWidget {
  const WalkInScreen({super.key});
  @override
  ConsumerState<WalkInScreen> createState() => _WalkInScreenState();
}

class _WalkInScreenState extends ConsumerState<WalkInScreen> {
  final email = TextEditingController(), reason = TextEditingController();
  final form = GlobalKey<FormState>();
  String? doctorId, slotId, selectedPatientId;
  bool busy = false;
  @override
  void dispose() {
    email.dispose();
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    doctorId ??= repo.doctors.firstOrNull?.id;
    final slots = doctorId == null
        ? const AsyncData<List<ServerSlot>>([])
        : ref.watch(
            availableSlotsProvider((
              doctorId: doctorId!,
              date: dateKey(pakistanTime(DateTime.now())),
            )),
          );
    return WorkspacePage(
      title: 'Make room for a walk-in.',
      subtitle: Environment.firestorePatientBackend
          ? 'Reserve a same-day slot for a patient who has already visited or booked with your hospital.'
          : 'Reserve a same-day available slot for a registered, verified patient. Staff can then check the patient in.',
      children: [
        Surface(
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (Environment.firestorePatientBackend)
                  DropdownButtonFormField<String>(
                    initialValue: selectedPatientId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Patient from your hospital',
                    ),
                    items: {for (final a in repo.appointments) a.patientId: a}
                        .values
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.patientId,
                            child: Text(
                              a.patientName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: busy
                        ? null
                        : (v) => setState(() => selectedPatientId = v),
                    validator: (v) => v == null
                        ? 'Choose a patient from your hospital records.'
                        : null,
                  )
                else
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Registered patient email',
                    ),
                    validator: (v) => v == null || !v.contains('@')
                        ? 'Enter the patient’s email.'
                        : null,
                  ),
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  initialValue: doctorId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Doctor'),
                  items: repo.doctors
                      .map(
                        (d) =>
                            DropdownMenuItem(value: d.id, child: Text(d.name)),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (v) => setState(() {
                          doctorId = v;
                          slotId = null;
                        }),
                ),
                const SizedBox(height: 22),
                slots.when(
                  loading: () => const CircularProgressIndicator(),
                  error: (e, s) =>
                      const Text('Could not load today’s availability.'),
                  data: (list) {
                    final available = list.where((s) => s.available).toList();
                    return available.isEmpty
                        ? const Text(
                            'No same-day slots are available for this doctor.',
                          )
                        : Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: available
                                .map(
                                  (s) => ChoiceChip(
                                    label: Text(s.label),
                                    selected: s.id == slotId,
                                    onSelected: busy
                                        ? null
                                        : (_) => setState(() => slotId = s.id),
                                  ),
                                )
                                .toList(),
                          );
                  },
                ),
                const SizedBox(height: 22),
                TextFormField(
                  controller: reason,
                  maxLength: 300,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Brief visit reason',
                  ),
                  validator: (v) => (v?.trim().length ?? 0) < 5
                      ? 'Enter at least 5 characters.'
                      : null,
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: busy || slotId == null
                      ? null
                      : () async {
                          if (!form.currentState!.validate()) {
                            return;
                          }
                          setState(() => busy = true);
                          final ok = await performAction(
                            context,
                            'createWalkIn',
                            {
                              'requestId': FirebaseFirestore.instance
                                  .collection('appointments')
                                  .doc()
                                  .id,
                              'slotId': slotId,
                              'patientEmail': email.text.trim(),
                              if (Environment.firestorePatientBackend)
                                'sourceAppointmentId': repo.appointments
                                    .where(
                                      (a) => a.patientId == selectedPatientId,
                                    )
                                    .firstOrNull
                                    ?.id,
                              'reason': reason.text.trim(),
                            },
                            success: 'Walk-in appointment confirmed. Open Visits to check the patient in.',
                          );
                          if (mounted) {
                            setState(() => busy = false);
                            if (ok) {
                              slotId = null;
                            }
                          }
                        },
                  child: Text(
                    busy ? 'Reserving…' : 'Confirm walk-in appointment',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
