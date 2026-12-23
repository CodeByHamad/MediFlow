import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/widgets/ui.dart';
import '../core/services/firebase_bootstrap.dart';
import '../core/services/environment.dart';
import '../features/patient/presentation/patient_controller.dart';
import 'theme/app_theme.dart';

const destinations = [
  ('/', 'Overview', CupertinoIcons.square_grid_2x2),
  ('/explore', 'Find care', CupertinoIcons.compass),
  ('/appointments', 'Appointments', CupertinoIcons.calendar),
  ('/queue', 'My queue', CupertinoIcons.waveform_path),
  ('/profile', 'My profile', CupertinoIcons.person),
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;
  int get selected => path.startsWith('/doctor') || path.startsWith('/book')
      ? 1
      : path.startsWith('/appointment')
      ? 2
      : destinations.indexWhere((d) => d.$1 == path);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewport = MediaQuery.sizeOf(context);
    final desktop = viewport.width >= 1100;
    ref.watch(patientControllerProvider);
    final repo = ref.read(patientRepositoryProvider);
    // Android may report an empty viewport while creating or restoring a surface.
    if (viewport.isEmpty) {
      return const SizedBox.shrink();
    }
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (desktop) _sidebar(context),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: desktop ? 88 : 74,
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop ? 36 : 20,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      border: Border(
                        bottom: BorderSide(
                          color: Theme.of(context).dividerColor
                              .withValues(alpha: .65),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (!desktop)
                          const BrandMark(compact: true)
                        else ...[
                          const Icon(
                            CupertinoIcons.location_solid,
                            size: 17,
                            color: AppColors.teal,
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Karachi, Pakistan',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Tag('Demo location'),
                        ],
                        const Spacer(),
                        if (desktop) ...[
                          Text(
                            DateFormat('EEE, MMM d, yyyy')
                                .format(DateTime.now()),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(width: 24),
                        ],
                        Tag(
                          repo.isRemote
                              ? Environment.label
                              : (desktop ? 'Local demo' : 'Demo'),
                          icon: CupertinoIcons.circle_filled,
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          onPressed: () => context.push('/notifications'),
                          icon: const Icon(CupertinoIcons.bell, size: 22),
                          tooltip: 'Notifications',
                        ),
                        if (desktop) ...[
                          const SizedBox(width: 16),
                          Container(
                            width: 1,
                            height: 28,
                            color: Theme.of(context).dividerColor,
                          ),
                          const SizedBox(width: 20),
                          InkWell(
                            onTap: () => context.go('/profile'),
                            borderRadius: BorderRadius.circular(24),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0xFFE2EEEA),
                              child: Text(
                                repo.profile.name.trim().isEmpty
                                    ? 'A'
                                    : repo.profile.name.trim()[0].toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.tealDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (FirebaseBootstrap.error != null || repo.storageRecovered)
                    MaterialBanner(
                      content: Text(
                        FirebaseBootstrap.error ?? 'Saved demo data could not be read. A fresh demo has been loaded.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => context.go('/profile'),
                          child: const Text('Details'),
                        ),
                      ],
                    ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: desktop ? null : _bottomNav(context),
    );
  }

  Widget _sidebar(BuildContext context) => Container(
    width: 234,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(right: BorderSide(color: Theme.of(context).dividerColor)),
    ),
    padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.only(left: 8), child: BrandMark()),
        const SizedBox(height: 14),
        const Padding(
          padding: EdgeInsets.only(left: 10),
          child: Text(
            'A little care. A better everyday.',
            style: TextStyle(fontSize: 10, letterSpacing: .1),
          ),
        ),
        const SizedBox(height: 48),
        const Padding(
          padding: EdgeInsets.only(left: 14, bottom: 15),
          child: Text(
            'YOUR WORKSPACE',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
              letterSpacing: 1.8,
            ),
          ),
        ),
        for (var i = 0; i < destinations.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: i == selected
                  ? Theme.of(context).colorScheme.primary.withValues(alpha: .09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.go(destinations[i].$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        destinations[i].$3,
                        size: 20,
                        color: i == selected
                            ? Theme.of(context).colorScheme.primary
                            : AppColors.muted,
                      ),
                      const SizedBox(width: 13),
                      Text(
                        destinations[i].$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: i == selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: i == selected
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                      if (i == selected) ...[
                        const Spacer(),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        const Spacer(),
        Surface(
          padding: const EdgeInsets.all(18),
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .05),
          border: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                CupertinoIcons.heart_circle,
                color: AppColors.teal,
                size: 30,
              ),
              const SizedBox(height: 14),
              Text(
                'Care, without the wait.',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 7),
              const Text(
                'Find your specialist and make time for your health.',
                style: TextStyle(fontSize: 11, height: 1.7),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => context.go('/explore'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 44),
                  ),
                  child: const Text(
                    'Find a doctor',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.only(left: 10),
          child: Text(
            'MEDIFLOW  /  PATIENT PORTAL',
            style: TextStyle(
              fontSize: 8,
              letterSpacing: 1.3,
              color: AppColors.muted,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _bottomNav(BuildContext context) {
    const indices = [0, 1, 2, 4];
    const labels = ['Home', 'Explore', 'Bookings', 'Profile'];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface
                    .withValues(alpha: .95),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Row(
                children: [
                  for (var n = 0; n < indices.length; n++)
                    Expanded(
                      child: Semantics(
                        selected: selected == indices[n],
                        child: InkWell(
                          onTap: () => context.go(destinations[indices[n]].$1),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                destinations[indices[n]].$3,
                                size: 21,
                                color: selected == indices[n]
                                    ? Theme.of(context).colorScheme.primary
                                    : AppColors.muted,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                labels[n],
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: selected == indices[n]
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected == indices[n]
                                      ? Theme.of(context).colorScheme.primary
                                      : AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.tealDark,
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Icon(CupertinoIcons.plus, color: Colors.white, size: 25),
      ),
      const SizedBox(width: 10),
      Text(
        'medi',
        style: TextStyle(
          fontSize: compact ? 21 : 25,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          color: Theme.of(context).textTheme.titleLarge?.color,
        ),
      ),
      Text(
        'flow',
        style: TextStyle(
          fontSize: compact ? 21 : 25,
          fontWeight: FontWeight.w500,
          letterSpacing: -1,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ],
  );
}
