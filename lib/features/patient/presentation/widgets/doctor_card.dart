import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/ui.dart';
import '../../domain/models.dart';

class DoctorCard extends StatelessWidget {
  const DoctorCard({super.key, required this.doctor});
  final Doctor doctor;
  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DoctorAvatar(doctor, size: 64),
            const Spacer(),
            if (doctor.rating > 0)
              const Icon(
                CupertinoIcons.star_fill,
                size: 12,
                color: Color(0xFFB88A32),
              ),
            const SizedBox(width: 4),
            Text(
              doctor.rating > 0 ? doctor.rating.toString() : 'Specialist',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          doctor.name,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 14),
        ),
        const SizedBox(height: 5),
        Text(
          '${doctor.specialty} · ${doctor.experience} years experience',
          style: const TextStyle(fontSize: 10),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(
              CupertinoIcons.location,
              size: 12,
              color: AppColors.muted,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                doctor.hospital,
                style: const TextStyle(fontSize: 10),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Divider(color: Theme.of(context).dividerColor, height: 1),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${doctor.currency} ${NumberFormat('#,###').format(doctor.fee)}',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  const Text('per consultation', style: TextStyle(fontSize: 9)),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: () => context.push('/doctor/${doctor.id}'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('View profile', style: TextStyle(fontSize: 10)),
            ),
          ],
        ),
      ],
    ),
  );
}
