import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import 'patient_controller.dart';

class DoctorScreen extends ConsumerWidget {
  const DoctorScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final matches = ref
        .watch(patientRepositoryProvider)
        .doctors
        .where((d) => d.id == id);
    if (matches.isEmpty) {
      return const DetailLayout(
        title: 'Doctor',
        child: EmptyState(
          title: 'Doctor not found',
          message: 'Return to Explore to find a specialist.',
        ),
      );
    }
    final doctor = matches.first;
    final remote = ref.watch(patientRepositoryProvider).isRemote;
    return DetailLayout(
      title: 'Your care partner',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DoctorAvatar(doctor, size: 94, radius: 22),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Tag(
                            remote ? 'Hospital specialist' : 'Demo specialist',
                            icon: CupertinoIcons.heart_circle,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            doctor.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(doctor.specialty),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Wrap(
                  spacing: 28,
                  runSpacing: 16,
                  children: [
                    if (doctor.rating > 0)
                      _Stat(
                        CupertinoIcons.star,
                        '${doctor.rating}',
                        'Demo rating',
                      ),
                    _Stat(
                      CupertinoIcons.briefcase,
                      '${doctor.experience} years',
                      'Experience',
                    ),
                    if (!remote)
                      _Stat(
                        CupertinoIcons.clock,
                        '${doctor.consultationMinutes} minutes',
                        'Consultation',
                      ),
                  ],
                ),
                const SizedBox(height: 26),
                Divider(color: Theme.of(context).dividerColor),
                const SizedBox(height: 20),
                const SectionHeading('A little about your doctor'),
                if (doctor.qualifications.isNotEmpty) ...[
                  Text(
                    doctor.qualifications,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 14),
                ],
                Text(doctor.bio, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 24),
                const SectionHeading('Where you’ll meet'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const IconTile(CupertinoIcons.building_2_fill),
                  title: Text(
                    doctor.hospital,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: const Text('In-person consultation'),
                ),
                const SizedBox(height: 20),
                Text(
                  remote
                      ? 'Profile information is supplied by the hospital. Appointment times are confirmed when you book.'
                      : 'All profiles and ratings are fictional demonstration data. No real medical appointments are made in this version.',
                  style: TextStyle(fontSize: 12, height: 1.7),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Surface(
            child: Wrap(
              spacing: 24,
              runSpacing: 20,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Consultation fee'),
                    const SizedBox(height: 5),
                    Text(
                      '${doctor.currency} ${NumberFormat('#,###').format(doctor.fee)}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: doctor.active
                      ? () => context.push('/book/${doctor.id}')
                      : null,
                  icon: const Icon(
                    CupertinoIcons.calendar_badge_plus,
                    size: 18,
                  ),
                  label: Text(
                    !doctor.active
                        ? 'Currently unavailable'
                        : remote
                        ? 'Book a visit'
                        : 'Book a demo visit',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.value, this.label);
  final IconData icon;
  final String value, label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconTile(icon),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 13),
          ),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    ],
  );
}
