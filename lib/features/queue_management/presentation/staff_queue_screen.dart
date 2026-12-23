import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../patient/data/firestore_repository.dart';
import '../../patient/presentation/patient_controller.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../hospital_admin/presentation/workspace_widgets.dart';

class StaffQueueScreen extends ConsumerStatefulWidget {
  const StaffQueueScreen({super.key});
  @override
  ConsumerState<StaffQueueScreen> createState() => _StaffQueueScreenState();
}

class _StaffQueueScreenState extends ConsumerState<StaffQueueScreen> {
  String? doctorId;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final session = ref.watch(sessionProvider).asData!.value!;
    final repo = ref.watch(patientRepositoryProvider);
    doctorId ??= session.doctorId ?? repo.doctors.firstOrNull?.id;
    final queues = ref.watch(workspaceProvider('queues'));
    final entries = ref.watch(workspaceProvider('queue_entries'));
    final queue = queues.asData?.value
        .where(
          (q) =>
              q.string('doctorId') == doctorId &&
              q.string('date') == dateKey(pakistanTime(DateTime.now())),
        )
        .firstOrNull;
    final list =
        entries.asData?.value
            .where(
              (e) =>
                  e.string('sessionId') == queue?.id &&
                  [
                    'waiting',
                    'called',
                    'in_consultation',
                  ].contains(e.string('status')),
            )
            .toList() ??
        [];
    list.sort((a, b) => a.integer('token').compareTo(b.integer('token')));
    final current = repo.appointments
        .where((a) => a.id == queue?.data['currentAppointmentId'])
        .firstOrNull;
    Future<void> action(String type) async {
      setState(() => busy = true);
      await performAction(context, 'queueAction', {
        'sessionId': queue!.id,
        'action': type,
      }, success: 'Queue updated.');
      if (mounted) {
        setState(() => busy = false);
      }
    }

    return WorkspacePage(
      title: 'Care, one person at a time.',
      subtitle: 'A live view of today’s checked-in patients. All changes are confirmed by the server.',
      children: [
        if (session.role == UserRole.admin) ...[
          DropdownButtonFormField<String>(
            initialValue: doctorId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Doctor'),
            items: repo.doctors
                .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name)))
                .toList(),
            onChanged: busy ? null : (v) => setState(() => doctorId = v),
          ),
          const SizedBox(height: 24),
        ],
        if (queues.isLoading || entries.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (queues.hasError || entries.hasError)
          const EmptyState(
            title: 'Queue unavailable',
            message: 'Check your connection and try again.',
          )
        else if (queue == null)
          const EmptyState(
            title: 'No one is waiting just yet',
            message: 'Patients appear after authorized hospital check-in.',
            icon: CupertinoIcons.waveform_path,
          )
        else ...[
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(
                  current == null
                      ? 'Ready for the next patient?'
                      : 'Currently serving A-${queue.integer('currentToken').toString().padLeft(3, '0')}',
                ),
                if (current != null) ...[
                  Text(
                    current.patientName,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Tag(current.lifecycle.name.replaceAll('_', ' ')),
                  const SizedBox(height: 20),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton(
                      onPressed: busy || current != null
                          ? null
                          : () => action('call_next'),
                      child: const Text('Call next patient'),
                    ),
                    FilledButton(
                      onPressed: busy || current?.lifecycle.name != 'checked_in'
                          ? null
                          : () => action('start'),
                      child: const Text('Start consultation'),
                    ),
                    FilledButton(
                      onPressed:
                          busy || current?.lifecycle.name != 'in_consultation'
                          ? null
                          : () => action('complete'),
                      child: const Text('Complete'),
                    ),
                    OutlinedButton(
                      onPressed: busy || current?.lifecycle.name != 'checked_in'
                          ? null
                          : () => action('defer'),
                      child: const Text('Temporarily unavailable'),
                    ),
                    OutlinedButton(
                      onPressed: busy || current?.lifecycle.name != 'checked_in'
                          ? null
                          : () => action('no_show'),
                      child: const Text('Mark no-show'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionHeading(
            'Checked-in patients',
            subtitle: '${list.length} active in this session',
          ),
          for (final e in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Surface(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Tag('A-${e.integer('token').toString().padLeft(3, '0')}'),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        repo.appointments
                                .where((a) => a.id == e.id)
                                .firstOrNull
                                ?.patientName ??
                            'Patient',
                      ),
                    ),
                    Tag(e.string('status').replaceAll('_', ' ')),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
