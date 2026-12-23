import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import '../../patient/data/demo_catalog.dart';
import '../../patient/domain/models.dart';
import '../../patient/presentation/patient_controller.dart';
import '../../patient/data/firestore_repository.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../authentication/presentation/auth_controller.dart';

class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key, required this.doctorId});
  final String doctorId;
  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  DateTime date = careDateToday().add(const Duration(days: 1));
  String? slot;
  String? selectedSlotId;
  int step = 0;
  bool saving = false;
  String? error;
  final reason = TextEditingController();
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> confirm() async {
    if (saving) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final a = await ref
          .read(patientControllerProvider.notifier)
          .book(
            doctorId: widget.doctorId,
            date: date,
            slot: slot!,
            reason: reason.text,
            slotId: selectedSlotId,
          );
      if (!mounted) {
        return;
      }
      context.replace('/appointment/${a.id}');
      showFeedback(
        context,
        ref.read(patientRepositoryProvider).isRemote
            ? 'Appointment confirmed by the server.'
            : 'Demo visit saved on this device.',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = ref.read(patientRepositoryProvider).isRemote
              ? friendlyError(e)
              : e is StateError
              ? e.message.toString()
              : 'Could not save your demo visit. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final repo = ref.read(patientRepositoryProvider);
    final matches = repo.doctors.where((d) => d.id == widget.doctorId);
    if (matches.isEmpty || !matches.first.active) {
      return const DetailLayout(
        title: 'Book a visit',
        child: EmptyState(
          title: 'Doctor unavailable',
          message: 'Return to Explore and choose a doctor.',
        ),
      );
    }
    final doctor = matches.first;
    final availability = repo.isRemote
        ? ref.watch(
            availableSlotsProvider((doctorId: doctor.id, date: dateKey(date))),
          )
        : const AsyncData<List<ServerSlot>>([]);
    final serverSlots = availability.asData?.value ?? [];
    final options = repo.isRemote
        ? serverSlots
              .where(
                (s) =>
                    s.data['blocked'] != true &&
                    s.startsAt.isAfter(DateTime.now()),
              )
              .map((s) => s.label)
              .toList()
        : timeSlots;
    final taken = repo.appointments
        .where(
          (a) =>
              a.doctorId == doctor.id &&
              a.status == AppointmentStatus.upcoming &&
              DateUtils.isSameDay(a.date, date),
        )
        .map((a) => a.slot)
        .toSet();
    return DetailLayout(
      title: 'Make time for your health',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tag(
            repo.isRemote
                ? Environment.emulator
                      ? 'Server-confirmed booking · Firebase Emulator'
                      : Environment.sampleCatalog
                      ? 'Live Firebase · Sample clinic booking'
                      : 'Server-confirmed booking'
                : 'Local demo · No real appointment will be made',
            icon: CupertinoIcons.info_circle,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: i <= step
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).dividerColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          [
                            '01  Date & time',
                            '02  Visit details',
                            '03  Review',
                          ][i],
                          style: TextStyle(
                            fontSize: 10,
                            color: i == step
                                ? Theme.of(context).colorScheme.primary
                                : null,
                            fontWeight: i == step
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    DoctorAvatar(doctor),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doctor.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '${doctor.specialty} · ${doctor.hospital}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Divider(color: Theme.of(context).dividerColor),
                const SizedBox(height: 22),
                if (step == 0) ...[
                  SectionHeading(
                    'Choose your day',
                    subtitle: DateFormat('MMMM yyyy').format(date),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 1; i <= 14; i++)
                          Builder(
                            builder: (context) {
                              final d = careDateToday().add(Duration(days: i));
                              final selected = DateUtils.isSameDay(d, date);
                              return Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: Semantics(
                                  selected: selected,
                                  button: true,
                                  label: DateFormat('EEEE MMMM d').format(d),
                                  child: InkWell(
                                    onTap: () => setState(() {
                                      date = d;
                                      slot = null;
                                      selectedSlotId = null;
                                      error = null;
                                    }),
                                    borderRadius: BorderRadius.circular(15),
                                    child: Container(
                                      width: 63,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                            : Theme.of(context)
                                                  .scaffoldBackgroundColor,
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            DateFormat('EEE').format(d),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: selected
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .onPrimary
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            '${d.day}',
                                            style: TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w600,
                                              color: selected
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .onPrimary
                                                  : null,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  SectionHeading(
                    'A time that works for you',
                    subtitle: repo.isRemote
                        ? 'Live availability · Pakistan time (PKT)'
                        : 'Demo slots · Pakistan time (PKT) · 30-minute visits',
                  ),
                  if (availability.isLoading)
                    const Center(child: CircularProgressIndicator()),
                  if (availability.hasError)
                    const Text(
                      'Availability could not be loaded. Check your connection.',
                    ),
                  if (repo.isRemote && availability.hasValue && options.isEmpty)
                    const Text(
                      'No available appointments on this day. Try another date.',
                    ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final s in options)
                        ChoiceChip(
                          label: Text(s, style: const TextStyle(fontSize: 12)),
                          selected: slot == s,
                          onSelected:
                              taken.contains(s) ||
                                  (repo.isRemote &&
                                      !serverSlots.any(
                                        (entry) =>
                                            entry.label == s && entry.available,
                                      ))
                              ? null
                              : (_) => setState(() {
                                  slot = s;
                                  selectedSlotId = repo.isRemote
                                      ? serverSlots
                                            .firstWhere(
                                              (entry) => entry.label == s,
                                            )
                                            .id
                                      : null;
                                  error = null;
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    repo.isRemote
                        ? 'Disabled slots are reserved or unavailable. Confirmation requires a successful server response.'
                        : 'Disabled slots are already reserved on this device.',
                    style: TextStyle(fontSize: 11),
                  ),
                ],
                if (step == 1)
                  Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeading(
                          'What brings you in?',
                          subtitle:
                              'A short note helps prepare for your visit.',
                        ),
                        TextFormField(
                          controller: reason,
                          maxLines: 4,
                          maxLength: 300,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'For example: a routine consultation',
                          ),
                          validator: (v) => (v?.trim().length ?? 0) < 5
                              ? 'Please enter at least 5 characters.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Use fictional information in this demo. Please do not enter private medical information.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                if (step == 2) ...[
                  SectionHeading(
                    'One last look',
                    subtitle: repo.isRemote
                        ? 'Review your appointment before confirming.'
                        : 'Review your demo visit before saving.',
                  ),
                  _ReviewRow('Hospital', doctor.hospital),
                  _ReviewRow('Department', doctor.specialty),
                  _ReviewRow(
                    'Date',
                    DateFormat('EEEE, d MMMM yyyy').format(date),
                  ),
                  _ReviewRow('Time', '$slot · PKT'),
                  _ReviewRow('Visit note', reason.text.trim()),
                  const Divider(),
                  _ReviewRow(
                    'Consultation fee',
                    '${doctor.currency} ${NumberFormat('#,###').format(doctor.fee)}',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    repo.isRemote
                        ? Environment.emulator
                              ? 'No payment will be collected. Your slot is reserved by the server when you confirm. Emulator records are fictional.'
                              : Environment.sampleCatalog
                              ? 'This sample clinic booking is for testing and does not reserve real medical care. No payment is collected. Your booking is saved only after the server reserves the selected time.'
                              : 'No payment is collected in the app. Your appointment is confirmed only after the server reserves the selected time.'
                        : 'No payment will be collected. This saves a local demonstration appointment only. Server availability is not checked in demo mode.',
                    style: TextStyle(fontSize: 12, height: 1.8),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Row(
                  children: [
                    if (step > 0) ...[
                      OutlinedButton(
                        onPressed: saving ? null : () => setState(() => step--),
                        child: const Text('Back'),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: saving
                            ? null
                            : () {
                                if (step == 0) {
                                  if (slot == null) {
                                    setState(
                                      () =>
                                          error = 'Choose a time to continue.',
                                    );
                                  } else {
                                    setState(() {
                                      step++;
                                      error = null;
                                    });
                                  }
                                } else if (step == 1) {
                                  if (form.currentState!.validate()) {
                                    setState(() => step++);
                                  }
                                } else {
                                  confirm();
                                }
                              },
                        child: saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                step == 2
                                    ? (repo.isRemote
                                          ? 'Confirm appointment'
                                          : 'Confirm demo visit')
                                    : 'Continue',
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 100, child: Text(label)),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 13),
          ),
        ),
      ],
    ),
  );
}
