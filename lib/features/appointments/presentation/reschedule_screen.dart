import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../patient/data/demo_catalog.dart';
import '../../patient/data/firestore_repository.dart';
import '../../patient/presentation/patient_controller.dart';

class RescheduleScreen extends ConsumerStatefulWidget {
  const RescheduleScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends ConsumerState<RescheduleScreen> {
  DateTime date = careDateToday().add(const Duration(days: 1));
  String? slot, slotId;
  bool busy = false;
  String? error;
  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    final appointment = repo.appointments
        .where((a) => a.id == widget.id)
        .firstOrNull;
    if (appointment == null || !appointment.canChange) {
      return const DetailLayout(
        title: 'Reschedule',
        child: EmptyState(
          title: 'This visit cannot be rescheduled',
          message: 'Only confirmed appointments can be changed.',
        ),
      );
    }
    final slots = repo.isRemote
        ? ref.watch(
            availableSlotsProvider((
              doctorId: appointment.doctorId,
              date: dateKey(date),
            )),
          )
        : const AsyncData<List<ServerSlot>>([]);
    final options = repo.isRemote
        ? slots.asData?.value.where((s) => s.available).toList() ?? []
        : <ServerSlot>[];
    return DetailLayout(
      title: 'Find a better time.',
      child: Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your current time: ${DateFormat('d MMM yyyy').format(appointment.date)} · ${appointment.slot} PKT',
            ),
            const SizedBox(height: 22),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: careDateToday(),
                        lastDate: careDateToday().add(const Duration(days: 14)),
                      );
                      if (d != null) {
                        setState(() {
                          date = d;
                          slot = null;
                          slotId = null;
                        });
                      }
                    },
              child: Text(DateFormat('EEE, d MMM yyyy').format(date)),
            ),
            const SizedBox(height: 20),
            if (slots.isLoading)
              const Center(child: CircularProgressIndicator())
            else if (slots.hasError)
              const Text('Could not load availability. Check your connection.')
            else if (repo.isRemote && options.isEmpty)
              const Text('No available slots on this date.')
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: repo.isRemote
                    ? options
                          .map(
                            (s) => ChoiceChip(
                              label: Text(s.label),
                              selected: slotId == s.id,
                              onSelected: busy
                                  ? null
                                  : (_) => setState(() {
                                      slot = s.label;
                                      slotId = s.id;
                                    }),
                            ),
                          )
                          .toList()
                    : timeSlots
                          .map(
                            (s) => ChoiceChip(
                              label: Text(s),
                              selected: slot == s,
                              onSelected: busy
                                  ? null
                                  : (_) => setState(() => slot = s),
                            ),
                          )
                          .toList(),
              ),
            const SizedBox(height: 22),
            const Text(
              'Your current reservation is kept until the new time is successfully reserved. No change is confirmed while offline.',
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy || slot == null
                  ? null
                  : () async {
                      setState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ref
                            .read(patientControllerProvider.notifier)
                            .reschedule(
                              appointment.id,
                              date,
                              slot!,
                              slotId: slotId,
                            );
                        if (context.mounted) {
                          context.pop();
                          showFeedback(context, 'Appointment rescheduled.');
                        }
                      } catch (e) {
                        if (mounted) {
                          setState(
                            () => error = repo.isRemote
                                ? friendlyError(e)
                                : e.toString(),
                          );
                        }
                      } finally {
                        if (mounted) {
                          setState(() => busy = false);
                        }
                      }
                    },
              child: Text(
                busy ? 'Reserving your new time…' : 'Confirm new time',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
