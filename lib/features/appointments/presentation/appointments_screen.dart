import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import '../../patient/domain/models.dart';
import '../../patient/domain/patient_repository.dart';
import '../../patient/presentation/patient_controller.dart';

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key});
  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  AppointmentStatus status = AppointmentStatus.upcoming;
  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final repo = ref.read(patientRepositoryProvider);
    final appointments =
        repo.appointments
            .where(
              (a) => status == AppointmentStatus.cancelled
                  ? a.status == status || a.overdue
                  : a.status == status && !a.overdue,
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(patientControllerProvider.notifier).refresh();
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 20 : 32,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PageIntro(
                  'Your care, all together.',
                  'A little planning. A little more peace of mind.',
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<AppointmentStatus>(
                    segments: const [
                      ButtonSegment(
                        value: AppointmentStatus.upcoming,
                        label: Text('Upcoming'),
                      ),
                      ButtonSegment(
                        value: AppointmentStatus.completed,
                        label: Text('Completed'),
                      ),
                      ButtonSegment(
                        value: AppointmentStatus.cancelled,
                        label: Text('Closed'),
                      ),
                    ],
                    selected: {status},
                    onSelectionChanged: (v) => setState(() => status = v.first),
                  ),
                ),
                const SizedBox(height: 24),
                if (appointments.isEmpty)
                  EmptyState(
                    title: 'Nothing here just yet',
                    message: status == AppointmentStatus.upcoming
                        ? 'Find a doctor and book your next visit.'
                        : status == AppointmentStatus.cancelled
                        ? 'Cancelled, missed, and ended visits appear here.'
                        : 'Your ${status.name} visits will appear here.',
                    action: 'Find care',
                    onAction: () => context.go('/explore'),
                  ),
                for (final a in appointments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Surface(
                      child: Builder(
                        builder: (context) {
                          final d = repo.doctorFor(a);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  DoctorAvatar(d),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          d.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text(
                                          '${d.specialty} · ${d.hospital}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Tag(
                                    repo.isRemote
                                        ? a.statusLabel
                                        : a.status.name,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Wrap(
                                spacing: 20,
                                runSpacing: 14,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        CupertinoIcons.calendar,
                                        size: 17,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        DateFormat('EEE, d MMM yyyy')
                                            .format(a.date),
                                      ),
                                    ],
                                  ),
                                  Text('${a.slot} · PKT'),
                                  OutlinedButton(
                                    onPressed: () =>
                                        context.push('/appointment/${a.id}'),
                                    child: const Text('Visit details'),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                const Text(
                  'Local demonstration appointments · Stored on this device only',
                  style: TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppointmentDetailScreen extends ConsumerStatefulWidget {
  const AppointmentDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState
    extends ConsumerState<AppointmentDetailScreen> {
  bool saving = false;
  Future<void> cancel() async {
    final remote = ref.read(patientRepositoryProvider).isRemote;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          remote ? 'Cancel this appointment?' : 'Cancel this demo visit?',
        ),
        content: const Text(
          'The reserved time slot will become available again. You can book another visit whenever you’re ready.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep visit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel visit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => saving = true);
    try {
      await ref.read(patientControllerProvider.notifier).cancel(widget.id);
      if (mounted) {
        showFeedback(
          context,
          remote ? 'Appointment cancelled.' : 'Demo visit cancelled.',
        );
      }
    } catch (_) {
      if (mounted) {
        showFeedback(context, 'Could not cancel the visit. Please try again.');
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
    final repo = ref.read(patientRepositoryProvider);
    final matches = repo.appointments.where((a) => a.id == widget.id);
    if (matches.isEmpty) {
      return const DetailLayout(
        title: 'Visit details',
        child: EmptyState(
          title: 'Visit not found',
          message: 'This appointment is not available for your account.',
        ),
      );
    }
    final a = matches.first;
    final d = repo.doctorFor(a);
    return DetailLayout(
      title: 'Your appointment',
      child: Column(
        children: [
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconTile(
                      a.status == AppointmentStatus.cancelled
                          ? CupertinoIcons.xmark_circle
                          : CupertinoIcons.checkmark_seal,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            repo.isRemote
                                ? 'Appointment · ${a.statusLabel}'
                                : a.status == AppointmentStatus.cancelled
                                ? 'Demo visit cancelled'
                                : 'Your demo visit is saved',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            repo.isRemote
                                ? Environment.emulator
                                      ? 'Confirmed records · Firebase Emulator'
                                      : 'Synced with your care team'
                                : 'Local demonstration · No server booking',
                            style: TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    DoctorAvatar(d, size: 70),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(d.specialty),
                          Text(d.hospital),
                        ],
                      ),
                    ),
                  ],
                ),
                if (a.followUpDays != null) ...[
                  const SizedBox(height: 20),
                  Surface(
                    child: ListTile(
                      leading: const Icon(CupertinoIcons.calendar),
                      title: Text('Follow-up in ${a.followUpDays} days'),
                      subtitle: Text(
                        a.followUpAt == null
                            ? 'Book a new appointment when you are ready.'
                            : 'Recommended around ${DateFormat('d MMM yyyy').format(a.followUpAt!)}. Book a new appointment when you are ready.',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 32,
                  runSpacing: 20,
                  children: [
                    _Detail(
                      'Date',
                      DateFormat('EEE, d MMM yyyy').format(a.date),
                    ),
                    _Detail('Time', '${a.slot} · PKT'),
                    _Detail(
                      'Fee',
                      '${repo.isRemote ? a.currency : 'PKR'} ${NumberFormat('#,###').format(repo.isRemote ? a.fee : d.fee)}',
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _Detail('Visit note', a.reason),
                const SizedBox(height: 24),
                if (a.status == AppointmentStatus.upcoming) ...[
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: QrImageView(
                            data: repo.isRemote
                                ? 'mediflow:v1:${a.id}'
                                : 'mediflow-demo:${a.id}',
                            size: 172,
                            backgroundColor: Colors.white,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: Color(0xFF183D3B),
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: Color(0xFF183D3B),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          repo.isRemote
                              ? Environment.sampleCatalog
                                    ? 'SAMPLE APPOINTMENT · NOT FOR REAL HOSPITAL CHECK-IN'
                                    : 'PRESENT THIS QR TO AUTHORIZED HOSPITAL STAFF'
                              : 'DEMO QR · NOT VALID FOR HOSPITAL CHECK-IN',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 9, letterSpacing: .8),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          repo.isRemote
                              ? 'Contains only your appointment identifier. Staff validate it securely.'
                              : 'Contains only a local demo appointment identifier.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push('/queue'),
                        icon: const Icon(
                          CupertinoIcons.waveform_path,
                          size: 18,
                        ),
                        label: Text(
                          repo.isRemote ? 'Track live queue' : 'Preview queue',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: saving || !a.canChange ? null : cancel,
                        child: Text(
                          saving
                              ? 'Cancelling…'
                              : repo.isRemote
                              ? 'Cancel appointment'
                              : 'Cancel demo visit',
                        ),
                      ),
                      if (a.canChange)
                        OutlinedButton(
                          onPressed: () => context.push('/reschedule/${a.id}'),
                          child: const Text('Reschedule'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextButton.icon(
            onPressed: () => context.go('/appointments'),
            icon: const Icon(CupertinoIcons.calendar, size: 17),
            label: const Text('All appointments'),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 11)),
      const SizedBox(height: 6),
      Text(
        value,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13),
      ),
    ],
  );
}
