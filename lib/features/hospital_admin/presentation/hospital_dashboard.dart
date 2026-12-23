import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../patient/domain/models.dart';
import '../../patient/data/firestore_repository.dart';
import '../../patient/presentation/patient_controller.dart';
import '../../analytics/presentation/appointment_trend.dart';
import 'workspace_providers.dart';

class HospitalDashboard extends ConsumerWidget {
  const HospitalDashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider),
        session = ref.watch(sessionProvider).asData!.value!;
    final details = ref
        .watch(hospitalDetailsProvider(session.hospitalId!))
        .asData
        ?.value;
    final departments =
        ref.watch(workspaceProvider('departments')).asData?.value ??
        <CloudRecord>[];
    final requests =
        ref
            .watch(workspaceProvider('doctor_requests'))
            .asData
            ?.value
            .where((r) => r.string('status') == 'pending')
            .length ??
        0;
    final now = pakistanTime(DateTime.now()), today = dateKey(now);
    final visits =
        repo.appointments.where((a) => dateKey(a.date) == today).toList()
          ..sort((a, b) => a.slot.compareTo(b.slot));
    final waiting = visits
        .where(
          (a) => [
            AppointmentLifecycle.waiting,
            AppointmentLifecycle.checked_in,
          ].contains(a.lifecycle),
        )
        .length;
    final activeDoctors = repo.doctors.where((d) => d.active).length;
    final primary = Theme.of(context).colorScheme.primary;
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HOSPITAL OVERVIEW',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'A good day for\ngreat care.',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                      ],
                    ),
                  ),
                  const IconTile(CupertinoIcons.building_2_fill, size: 60),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F766E), Color(0xFF17534F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.checkmark_shield,
                          color: Color(0xFF9DE6D8),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'YOUR CONNECTED WORKSPACE',
                            style: const TextStyle(
                              color: Color(0xFFCEEFE8),
                              fontSize: 9,
                              letterSpacing: 1.3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      details?.string('name') ?? 'Your hospital',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.7,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      details?.string('area') ??
                          'Your team, thoughtfully organized.',
                      style: const TextStyle(
                        color: Color(0xFFCEE6E1),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.calendar,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            DateFormat('EEEE, d MMMM').format(now),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const Icon(
                          CupertinoIcons.circle_fill,
                          size: 7,
                          color: Color(0xFFA5EDBC),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Live',
                          style: TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, c) {
                  final count = c.maxWidth > 800 ? 4 : 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final m in [
                        (
                          '${visits.length}',
                          "Today’s appointments",
                          CupertinoIcons.calendar,
                          const Color(0xFF0F766E),
                        ),
                        (
                          '$activeDoctors',
                          'Active specialists',
                          CupertinoIcons.person_2,
                          const Color(0xFF5464A3),
                        ),
                        (
                          '$waiting',
                          'Patients waiting',
                          CupertinoIcons.clock,
                          const Color(0xFFAC7536),
                        ),
                        (
                          '${departments.where((d) => d.data['active'] == true).length}',
                          'Departments',
                          CupertinoIcons.square_grid_2x2,
                          const Color(0xFF8A638F),
                        ),
                      ])
                        SizedBox(
                          width: (c.maxWidth - (count - 1) * 12) / count,
                          child: Surface(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(m.$3, size: 22, color: m.$4),
                                const SizedBox(height: 16),
                                Text(
                                  m.$1,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  m.$2,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (departments.isEmpty ||
                  repo.doctors.isEmpty ||
                  requests > 0) ...[
                const SizedBox(height: 22),
                Surface(
                  color: primary.withValues(alpha: .06),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        requests > 0
                            ? 'Your team is growing.'
                            : 'Let’s get your hospital ready.',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        requests > 0
                            ? '$requests doctor ${requests == 1 ? 'request is' : 'requests are'} waiting for your approval.'
                            : departments.isEmpty
                            ? 'Start with a department, add your specialists, then set their available hours.'
                            : 'Add your specialists or approve their requests, then create their appointment hours.',
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.go(
                          requests > 0 || departments.isNotEmpty
                              ? '/staff/doctors'
                              : '/staff/departments',
                        ),
                        child: Text(
                          requests > 0
                              ? 'Review doctor requests'
                              : departments.isEmpty
                              ? 'Create first department'
                              : 'Add your first doctor',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              const SectionHeading('Make things happen'),
              LayoutBuilder(
                builder: (context, c) {
                  final count = c.maxWidth > 800 ? 4 : 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final a in const [
                        (
                          '/staff/check-in',
                          'Patient check-in',
                          'Scan or enter a visit ID',
                          CupertinoIcons.qrcode_viewfinder,
                        ),
                        (
                          '/staff/doctors',
                          'Your care team',
                          'Profiles & availability',
                          CupertinoIcons.person_2,
                        ),
                        (
                          '/staff/appointments',
                          'Appointments',
                          'Plan the day ahead',
                          CupertinoIcons.calendar,
                        ),
                        (
                          '/staff/queue',
                          'Live queue',
                          'Keep care moving',
                          CupertinoIcons.waveform_path,
                        ),
                      ])
                        SizedBox(
                          width: (c.maxWidth - (count - 1) * 12) / count,
                          child: Surface(
                            padding: EdgeInsets.zero,
                            child: InkWell(
                              onTap: () => context.go(a.$1),
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(a.$4, size: 24, color: primary),
                                    const SizedBox(height: 18),
                                    Text(
                                      a.$2,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      a.$3,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              AppointmentTrend(appointments: repo.appointments),
              const SizedBox(height: 26),
              Row(
                children: [
                  const Expanded(
                    child: SectionHeading('Today’s care schedule'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/staff/appointments'),
                    child: const Text('View all'),
                  ),
                ],
              ),
              if (visits.isEmpty)
                const EmptyState(
                  title: 'A fresh start to the day',
                  message: 'Appointments will appear here as patients book with your hospital.',
                  icon: CupertinoIcons.calendar,
                ),
              for (final a in visits.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Surface(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const IconTile(CupertinoIcons.person, size: 42),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.patientName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    '${a.slot} · ${repo.doctors.where((d) => d.id == a.doctorId).firstOrNull?.name ?? 'Specialist'}',
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Tag(a.lifecycle.name.replaceAll('_', ' ')),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class HospitalMoreScreen extends StatelessWidget {
  const HospitalMoreScreen({super.key});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageIntro(
              'Your hospital,\nall together.',
              'The everyday tools that keep your care team connected.',
            ),
            for (final item in const [
              (
                '/staff/queue',
                'Live queue',
                'Call patients and manage consultations',
                CupertinoIcons.waveform_path,
              ),
              (
                '/staff/check-in',
                'Patient check-in',
                'Scan an appointment QR or enter its ID',
                CupertinoIcons.qrcode_viewfinder,
              ),
              (
                '/staff/schedule',
                'Doctor availability',
                'Working days, leave and appointment hours',
                CupertinoIcons.clock,
              ),
              (
                '/staff/walk-in',
                'Walk-in appointments',
                'Reserve a visit for a returning patient',
                CupertinoIcons.person_badge_plus,
              ),
              (
                '/staff/analytics',
                'Hospital insights',
                'Activity, workload and visit trends',
                CupertinoIcons.chart_bar,
              ),
              (
                '/staff/hospital',
                'Hospital settings',
                'The information your patients rely on',
                CupertinoIcons.building_2_fill,
              ),
              (
                '/profile',
                'Account & preferences',
                'Your personal workspace settings',
                CupertinoIcons.person_crop_circle,
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Surface(
                  padding: const EdgeInsets.all(6),
                  child: ListTile(
                    onTap: () => context.go(item.$1),
                    leading: IconTile(item.$4),
                    title: Text(
                      item.$2,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      item.$3,
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: const Icon(
                      CupertinoIcons.chevron_right,
                      size: 16,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
