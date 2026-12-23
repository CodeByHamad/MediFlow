import '../../analytics/presentation/appointment_trend.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../patient/domain/models.dart';
import '../../patient/data/firestore_repository.dart';
import '../../patient/presentation/patient_controller.dart';
import 'workspace_widgets.dart';
import 'workspace_providers.dart';
import 'hospital_dashboard.dart';

class StaffDashboardScreen extends ConsumerWidget {
  const StaffDashboardScreen({super.key, this.analytics = false});
  final bool analytics;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    final session = ref.watch(sessionProvider).asData!.value!;
    final admin = session.role == UserRole.admin;
    if (admin && !analytics) return const HospitalDashboard();
    final today = dateKey(pakistanTime(DateTime.now()));
    final daily = repo.appointments
        .where((a) => dateKey(a.date) == today)
        .toList();
    final completed = daily
        .where((a) => a.lifecycle == AppointmentLifecycle.completed)
        .length;
    final waiting = daily
        .where((a) => a.lifecycle == AppointmentLifecycle.waiting)
        .length;
    final metrics = [
      ('${daily.length}', "Today's visits", CupertinoIcons.calendar),
      ('$waiting', 'Waiting patients', CupertinoIcons.person_2),
      ('$completed', 'Completed today', CupertinoIcons.checkmark_seal),
      (
        admin
            ? '${repo.doctors.length}'
            : '${daily.where((a) => a.lifecycle == AppointmentLifecycle.in_consultation).length}',
        admin ? 'Hospital doctors' : 'In consultation',
        CupertinoIcons.heart_circle,
      ),
    ];
    final total = repo.appointments.length;
    final cancelled = repo.appointments
        .where((a) => a.lifecycle == AppointmentLifecycle.cancelled)
        .length;
    final allCompleted = repo.appointments
        .where((a) => a.lifecycle == AppointmentLifecycle.completed)
        .length;
    final measured = repo.appointments
        .where(
          (a) =>
              a.checkedInAt != null &&
              a.startedAt != null &&
              a.startedAt!.isAfter(a.checkedInAt!),
        )
        .map((a) => a.startedAt!.difference(a.checkedInAt!).inSeconds / 60)
        .toList();
    final departments = admin
        ? ref.watch(workspaceProvider('departments')).asData?.value ??
              <CloudRecord>[]
        : <CloudRecord>[];
    return WorkspacePage(
      title: analytics
          ? 'A clearer view of care.'
          : 'Good ${DateTime.now().hour < 12 ? 'morning' : 'day'}, ${session.name.replaceFirst('Dr. ', '').split(' ').first}.',
      subtitle: analytics
          ? 'Analytics calculated from your hospital’s appointment records.'
          : '${admin ? 'Your hospital' : 'Your consultations'}, thoughtfully organized. All times PKT.',
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final n = c.maxWidth > 900
                ? 4
                : c.maxWidth >= 310
                ? 2
                : 1;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final m in metrics)
                  SizedBox(
                    width: (c.maxWidth - (n - 1) * 16) / n,
                    child: MetricCard(m.$1, m.$2, m.$3),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 26),
        AppointmentTrend(appointments: repo.appointments),
        const SizedBox(height: 24),
        if (analytics) ...[
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Across your recorded appointments'),
                Text(
                  'Completion rate: ${total == 0 ? '—' : (allCompleted / total * 100).toStringAsFixed(1)}${total == 0 ? '' : '%'}',
                ),
                const SizedBox(height: 8),
                Text(
                  'Cancellation rate: ${total == 0 ? '—' : (cancelled / total * 100).toStringAsFixed(1)}${total == 0 ? '' : '%'}',
                ),
                const SizedBox(height: 20),
                const SectionHeading('Doctor workload'),
                Text(
                  'Average recorded wait: ${measured.isEmpty ? 'Not enough completed timing data' : '${(measured.reduce((a, b) => a + b) / measured.length).toStringAsFixed(1)} minutes'}',
                ),
                const SizedBox(height: 20),
                for (final d in repo.doctors)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(d.name)),
                        Text(
                          '${repo.appointments.where((a) => a.doctorId == d.id).length} visits',
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                const SectionHeading('Department activity'),
                for (final department in departments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(department.string('name'))),
                        Text(
                          '${repo.appointments.where((a) => a.departmentId == department.id).length} visits',
                        ),
                      ],
                    ),
                  ),
                const Text(
                  'Rates cover the appointment records currently loaded for your hospital.',
                  style: TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ] else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: () => context.go('/staff/queue'),
                icon: const Icon(CupertinoIcons.waveform_path, size: 18),
                label: const Text('Open live queue'),
              ),
              if (admin)
                OutlinedButton(
                  onPressed: () => performAction(
                    context,
                    'sendHospitalReminders',
                    {},
                    success: 'Upcoming-visit reminders checked. New reminders appear in patient notifications.',
                  ),
                  child: const Text('Send upcoming reminders'),
                ),
              OutlinedButton.icon(
                onPressed: () =>
                    context.go(admin ? '/staff/check-in' : '/staff/schedule'),
                icon: Icon(
                  admin
                      ? CupertinoIcons.qrcode_viewfinder
                      : CupertinoIcons.clock,
                  size: 18,
                ),
                label: Text(admin ? 'Patient check-in' : 'Manage schedule'),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const SectionHeading('Today, at a glance'),
          if (daily.isEmpty)
            const EmptyState(
              title: 'A little breathing room',
              message: 'No appointments are recorded for today.',
            ),
          for (final a in daily.take(8))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Surface(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const IconTile(CupertinoIcons.calendar),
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
                            '${a.slot} · ${repo.doctors.where((d) => d.id == a.doctorId).firstOrNull?.name ?? a.doctorId}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Tag(a.lifecycle.name.replaceAll('_', ' ')),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
