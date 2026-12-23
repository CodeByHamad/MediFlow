import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../patient/data/firestore_repository.dart';
import '../../patient/presentation/patient_controller.dart';
import '../../hospital_admin/presentation/workspace_widgets.dart';

class StaffAppointmentsScreen extends ConsumerStatefulWidget {
  const StaffAppointmentsScreen({super.key});
  @override
  ConsumerState<StaffAppointmentsScreen> createState() =>
      _StaffAppointmentsScreenState();
}

class _StaffAppointmentsScreenState
    extends ConsumerState<StaffAppointmentsScreen> {
  String search = '', status = 'All', doctor = 'All';
  DateTime? date;
  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    final session = ref.watch(sessionProvider).asData!.value!;
    final admin = session.role == UserRole.admin;
    final list =
        repo.appointments
            .where(
              (a) =>
                  (status == 'All' || a.lifecycle.name == status) &&
                  (doctor == 'All' || a.doctorId == doctor) &&
                  (date == null || dateKey(a.date) == dateKey(date!)) &&
                  '${a.patientName} ${a.id}'.toLowerCase().contains(
                    search.toLowerCase(),
                  ),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return WorkspacePage(
      title: 'Every visit, in view.',
      subtitle: 'Appointments you’re authorized to manage. Dates and times are shown in PKT.',
      children: [
        if (admin) ...[
          FilledButton.icon(
            onPressed: () => context.go('/staff/walk-in'),
            icon: const Icon(CupertinoIcons.person_add, size: 18),
            label: const Text('Register walk-in'),
          ),
          const SizedBox(height: 20),
        ],
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search patient or appointment ID',
            prefixIcon: Icon(CupertinoIcons.search),
          ),
          onChanged: (v) => setState(() => search = v),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DropdownButton<String>(
              value: status,
              items: [
                const DropdownMenuItem(
                  value: 'All',
                  child: Text('All statuses'),
                ),
                ...[
                  'confirmed',
                  'waiting',
                  'checked_in',
                  'in_consultation',
                  'completed',
                  'cancelled',
                  'no_show',
                ].map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(s.replaceAll('_', ' ')),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => status = v!),
            ),
            if (admin)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: doctor,
                  items: [
                    const DropdownMenuItem(
                      value: 'All',
                      child: Text('All doctors'),
                    ),
                    ...repo.doctors.map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text(d.name, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => doctor = v!),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date ?? DateTime.now(),
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) {
                  setState(() => date = picked);
                }
              },
              icon: const Icon(CupertinoIcons.calendar, size: 17),
              label: Text(
                date == null
                    ? 'Filter date'
                    : DateFormat('d MMM yyyy').format(date!),
              ),
            ),
            if (date != null)
              TextButton(
                onPressed: () => setState(() => date = null),
                child: const Text('All dates'),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (list.isEmpty)
          const EmptyState(
            title: 'No matching visits',
            message: 'Try another date, doctor, or status.',
          ),
        for (final a in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconTile(CupertinoIcons.person),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.patientName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${DateFormat('d MMM').format(a.date)} · ${a.slot}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Tag(a.statusLabel),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    repo.doctors
                            .where((d) => d.id == a.doctorId)
                            .firstOrNull
                            ?.name ??
                        a.doctorId,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    'ID: ${a.id}',
                    style: const TextStyle(fontSize: 10),
                  ),
                  const SizedBox(height: 12),
                  Text(a.reason),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (admin && a.canCheckIn)
                        OutlinedButton(
                          onPressed: () => performAction(context, 'checkIn', {
                            'appointmentId': a.id,
                          }, success: 'Patient checked in.'),
                          child: const Text('Check in'),
                        ),
                      if (admin && a.canChange) ...[
                        OutlinedButton(
                          onPressed: () => context.push('/reschedule/${a.id}'),
                          child: const Text('Reschedule'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final yes = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Cancel this appointment?'),
                                content: const Text(
                                  'The patient will receive an in-app update.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Keep visit'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Cancel visit'),
                                  ),
                                ],
                              ),
                            );
                            if (yes == true && context.mounted) {
                              await performAction(
                                context,
                                'changeAppointment',
                                {'appointmentId': a.id, 'action': 'cancel'},
                              );
                            }
                          },
                          child: const Text('Cancel visit'),
                        ),
                      ],
                      if (!admin && a.lifecycle.name == 'completed')
                        OutlinedButton(
                          onPressed: () async {
                            final input = await editRecord(
                              context,
                              title: 'Recommend a follow-up',
                              fields: [
                                const FormFieldSpec(
                                  'days',
                                  'Follow-up after (days)',
                                  initial: '14',
                                  number: true,
                                ),
                              ],
                            );
                            if (input != null && context.mounted) {
                              await performAction(
                                context,
                                'recommendFollowUp',
                                {'appointmentId': a.id, ...input},
                                success: 'Follow-up recommendation saved.',
                              );
                            }
                          },
                          child: const Text('Recommend follow-up'),
                        ),
                      TextButton(
                        onPressed: () => context.go('/staff/queue'),
                        child: const Text('Open queue'),
                      ),
                      if (a.canMarkNoShow)
                        TextButton(
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                title: const Text('Mark this visit as missed?'),
                                content: const Text(
                                  'Confirm that the patient did not attend. The patient will receive an update.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, false),
                                    child: const Text('Keep visit'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, true),
                                    child: const Text('Mark missed'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true && context.mounted) {
                              await performAction(
                                context,
                                'markAppointmentNoShow',
                                {'appointmentId': a.id},
                                success: 'Appointment marked as no-show.',
                              );
                            }
                          },
                          child: const Text('Mark no-show'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
