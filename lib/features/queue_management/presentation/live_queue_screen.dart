import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../patient/domain/models.dart';
import '../../patient/presentation/patient_controller.dart';

class LiveQueueScreen extends ConsumerWidget {
  const LiveQueueScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    final queued =
        repo.appointments
            .where(
              (a) => [
                AppointmentLifecycle.waiting,
                AppointmentLifecycle.checked_in,
                AppointmentLifecycle.in_consultation,
              ].contains(a.lifecycle),
            )
            .toList()
          ..sort(
            (a, b) =>
                (a.checkedInAt ?? a.date).compareTo(b.checkedInAt ?? b.date),
          );
    if (queued.isEmpty) {
      return const DetailLayout(
        title: 'Your live queue',
        child: EmptyState(
          title: 'You’re not in a queue yet',
          message: 'Present your appointment QR to hospital staff during the check-in window. Your queue appears here after successful check-in.',
          icon: CupertinoIcons.qrcode_viewfinder,
        ),
      );
    }
    final a = queued.first;
    final doctor = repo.doctors.where((d) => d.id == a.doctorId).firstOrNull;
    final queue = ref.watch(queueSummaryProvider(a.sessionId));
    final entry = ref.watch(queueEntryProvider(a.id));
    return DetailLayout(
      title: 'A little more time for you',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tag(
            Environment.emulator
                ? 'Live queue · Firebase Emulator'
                : 'Live queue',
            icon: CupertinoIcons.waveform_path,
          ),
          const SizedBox(height: 24),
          queue.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => const EmptyState(
              title: 'Could not update queue',
              message: 'Reconnect to see the latest status.',
            ),
            data: (q) {
              if (entry.hasError) {
                return EmptyState(
                  title: 'Could not load your queue token',
                  message:
                      'Reconnect and retry to see your private queue details.',
                  action: 'Retry',
                  onAction: () {
                    ref.invalidate(queueEntryProvider(a.id));
                    ref.invalidate(queueSummaryProvider(a.sessionId));
                  },
                );
              }
              if (entry.isLoading) {
                return const Center(child: CircularProgressIndicator());
              }
              final e = entry.asData?.value;
              if (q == null || e == null) {
                return const EmptyState(
                  title: 'Queue details are not available yet',
                  message: 'Ask hospital reception to confirm your check-in. This screen updates automatically.',
                );
              }
              final yourTurn = q.data['currentAppointmentId'] == a.id;
              final order = List<String>.from(
                q.data['waitingIds'] as List? ?? [],
              );
              final ahead =
                  e.data['patientsAhead'] as int? ??
                  (order.contains(a.id)
                      ? order.indexOf(a.id) +
                            (q.data['currentAppointmentId'] != null ? 1 : 0)
                      : yourTurn
                      ? 0
                      : null);
              final duration = q.integer('consultationMinutes', 30);
              return Surface(
                child: Column(
                  children: [
                    const IconTile(CupertinoIcons.waveform_path, size: 64),
                    const SizedBox(height: 20),
                    Text(
                      doctor?.hospital ?? 'Your hospital',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${doctor?.name ?? 'Your doctor'} · ${doctor?.specialty ?? ''}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 30),
                    Text(
                      yourTurn ? 'IT’S YOUR TURN' : 'YOUR QUEUE TOKEN',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 10,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'A-${e.integer('token').toString().padLeft(3, '0')}',
                      style: Theme.of(context).textTheme.headlineLarge
                          ?.copyWith(fontSize: 58),
                    ),
                    const SizedBox(height: 16),
                    Tag(a.statusLabel),
                    const SizedBox(height: 30),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 28,
                      runSpacing: 20,
                      children: [
                        _QueueMetric(
                          'A-${q.integer('currentToken').toString().padLeft(3, '0')}',
                          'Currently serving',
                        ),
                        _QueueMetric(
                          yourTurn
                              ? '0'
                              : ahead == null
                              ? 'Updating…'
                              : '$ahead',
                          'Patients ahead',
                        ),
                        _QueueMetric(
                          yourTurn
                              ? 'Now'
                              : ahead == null
                              ? 'Updating…'
                              : '~${ahead * duration} min',
                          'Estimated wait',
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    LinearProgressIndicator(
                      value: yourTurn
                          ? 1
                          : ahead == null
                          ? null
                          : 1 / (ahead + 1),
                      minHeight: 7,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      q.date('updatedAt') == null
                          ? 'Updating…'
                          : 'Updated ${DateFormat('h:mm:ss a').format(q.date('updatedAt')!.toLocal())}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Waiting time is an estimate based on the patients ahead and the configured consultation duration. It can change during the session.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, height: 1.8),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QueueMetric extends StatelessWidget {
  const _QueueMetric(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(fontSize: 11)),
    ],
  );
}
