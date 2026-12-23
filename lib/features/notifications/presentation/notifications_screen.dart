import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../patient/domain/models.dart';
import '../../patient/presentation/patient_controller.dart';
import 'server_notifications_screen.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final repo = ref.read(patientRepositoryProvider);
    if (repo.isRemote) {
      return const ServerNotificationsScreen();
    }
    final appointments = repo.appointments.reversed.toList();
    return DetailLayout(
      title: 'Your care updates',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Local activity from your demo appointments. Push notifications are not connected.',
          ),
          const SizedBox(height: 24),
          if (appointments.isEmpty)
            const EmptyState(
              title: 'All quiet for now',
              message: 'Your demo appointment updates will appear here.',
              icon: CupertinoIcons.bell,
            ),
          for (final a in appointments)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Surface(
                padding: const EdgeInsets.all(16),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconTile(
                    a.status == AppointmentStatus.cancelled
                        ? CupertinoIcons.xmark_circle
                        : CupertinoIcons.calendar,
                  ),
                  title: Text(
                    a.status == AppointmentStatus.cancelled
                        ? 'Demo visit cancelled'
                        : 'Demo visit saved',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 13),
                  ),
                  subtitle: Text(
                    '${repo.doctors.firstWhere((d) => d.id == a.doctorId).name}\n${DateFormat('d MMM').format(a.date)} · ${a.slot}',
                    style: const TextStyle(fontSize: 11, height: 1.8),
                  ),
                  trailing: const Icon(CupertinoIcons.chevron_right, size: 15),
                  onTap: () => context.push('/appointment/${a.id}'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
