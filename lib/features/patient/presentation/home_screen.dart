import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../domain/models.dart';
import '../domain/patient_repository.dart';
import 'patient_controller.dart';
import 'widgets/doctor_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final repo = ref.read(patientRepositoryProvider);
    final featured = repo.doctors
        .where((doctor) => doctor.active)
        .take(2)
        .toList();
    final upcoming =
        repo.appointments
            .where(
              (a) =>
                  a.status == AppointmentStatus.upcoming &&
                  (a.lifecycle != AppointmentLifecycle.confirmed ||
                      (a.startsAt ?? a.date).isAfter(DateTime.now())),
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
            constraints: const BoxConstraints(maxWidth: 1420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YOUR HEALTH, A LITTLE SIMPLER',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.8,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Good ${_greeting()}, ${repo.profile.name.split(' ').first} ${String.fromCharCode(0x2600)}',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Let’s make a little time for your wellbeing.',
                          ),
                        ],
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width > 750)
                      OutlinedButton.icon(
                        onPressed: () => context.go('/appointments'),
                        icon: const Icon(CupertinoIcons.calendar, size: 16),
                        label: const Text('My appointments'),
                      ),
                  ],
                ),
                const SizedBox(height: 28),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 850;
                    final main = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _HeroCard(),
                        const SizedBox(height: 28),
                        const _SearchBar(),
                        const SizedBox(height: 30),
                        SectionHeading(
                          'Care for every part of you',
                          action: 'View all',
                          onTap: () => context.go('/explore'),
                        ),
                        const _Specialties(),
                        const SizedBox(height: 30),
                        SectionHeading(
                          'Meet your next care partner',
                          subtitle:
                              'Discover specialists from registered hospitals.',
                          action: 'View all',
                          onTap: () => context.go('/explore'),
                        ),
                        if (featured.isEmpty)
                          const EmptyState(
                            title: 'Doctors will appear here',
                            message: 'Hospitals can add their doctors and publish availability. Check back as the care network grows.',
                          )
                        else
                          LayoutBuilder(
                            builder: (context, c) => c.maxWidth > 500
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < featured.length;
                                        i++
                                      ) ...[
                                        if (i > 0) const SizedBox(width: 16),
                                        Expanded(
                                          child: DoctorCard(
                                            doctor: featured[i],
                                          ),
                                        ),
                                      ],
                                    ],
                                  )
                                : Column(
                                    children: [
                                      for (
                                        var i = 0;
                                        i < featured.length;
                                        i++
                                      ) ...[
                                        if (i > 0) const SizedBox(height: 16),
                                        DoctorCard(doctor: featured[i]),
                                      ],
                                    ],
                                  ),
                          ),
                        const SizedBox(height: 30),
                        SectionHeading(
                          'Good care, closer to home',
                          action: 'Hospitals',
                          onTap: () => context.go('/explore?tab=hospitals'),
                        ),
                        if (repo.hospitals.isEmpty)
                          const EmptyState(
                            title: 'No hospitals listed yet',
                            message: 'Registered hospitals will appear here once their profiles are available.',
                          )
                        else
                          _HospitalPreview(hospital: repo.hospitals.first),
                      ],
                    );
                    final side = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeading(
                          'Your next visit',
                          action: 'View all',
                          onTap: () => context.go('/appointments'),
                        ),
                        if (upcoming.isEmpty)
                          EmptyState(
                            title: 'Time for a check-in?',
                            message: 'Your next care journey starts here.',
                            action: 'Find care',
                            onAction: () => context.go('/explore'),
                          )
                        else
                          _UpcomingCard(
                            appointment: upcoming.first,
                            doctor: repo.doctorFor(upcoming.first),
                          ),
                        const SizedBox(height: 24),
                        const _QueueShortcut(),
                        const SizedBox(height: 24),
                        const _CareNote(),
                      ],
                    );
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: main),
                              const SizedBox(width: 28),
                              SizedBox(width: 292, child: side),
                            ],
                          )
                        : Column(
                            children: [main, const SizedBox(height: 30), side],
                          );
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      CupertinoIcons.heart,
                      size: 12,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 7),
                    const Flexible(
                      child: Text(
                        'Designed around you. Built for better care.',
                        style: TextStyle(fontSize: 10, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    return hour < 12
        ? 'morning'
        : hour < 17
        ? 'afternoon'
        : 'evening';
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final showArt = c.maxWidth > 560;
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1B403D)
              : const Color(0xFFE3F0EB),
          child: Stack(
            children: [
              Positioned(
                right: -85,
                top: -80,
                child: Container(
                  width: 330,
                  height: 330,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.teal.withValues(alpha: .08),
                      width: 40,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(28),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface
                                  .withValues(alpha: .65),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.heart_fill,
                                  size: 11,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'A healthier everyday starts here',
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Good care.\nMade simple.',
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(
                                  fontSize: showArt ? 38 : 33,
                                  height: 1.15,
                                  letterSpacing: -1.6,
                                ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'The right specialist. The right time.\nA little more peace of mind.',
                            style: TextStyle(fontSize: 12, height: 1.8),
                          ),
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: () => context.go('/explore'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 46),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Find your doctor',
                                  style: TextStyle(fontSize: 12),
                                ),
                                SizedBox(width: 18),
                                Icon(CupertinoIcons.arrow_up_right, size: 16),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showArt)
                      const SizedBox(
                        width: 180,
                        height: 250,
                        child: _CareIllustration(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _CareIllustration extends StatelessWidget {
  const _CareIllustration();
  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: 174,
        height: 174,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: .25),
          border: Border.all(color: Colors.white.withValues(alpha: .5)),
        ),
      ),
      Container(
        width: 140,
        height: 140,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFC8DFD5),
          border: Border.all(
            color: Colors.white.withValues(alpha: .4),
            width: 8,
          ),
        ),
      ),
      Transform.rotate(
        angle: -.12,
        child: Container(
          width: 102,
          height: 120,
          decoration: BoxDecoration(
            color: AppColors.tealDark,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: AppColors.tealDark.withValues(alpha: .15),
                blurRadius: 24,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: const Icon(
            CupertinoIcons.heart_fill,
            color: Color(0xFFDCF2E9),
            size: 53,
          ),
        ),
      ),
      Positioned(
        top: 27,
        right: 4,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            CupertinoIcons.plus,
            size: 25,
            color: AppColors.tealDark,
          ),
        ),
      ),
      Positioned(
        bottom: 27,
        left: 0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: AppColors.tealDark.withValues(alpha: .06),
                blurRadius: 16,
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.checkmark_shield,
                size: 19,
                color: AppColors.tealDark,
              ),
              SizedBox(width: 8),
              Text(
                'You’re in good hands',
                style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _SearchBar extends StatefulWidget {
  const _SearchBar();
  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void search() => context.go(
    Uri(
      path: '/explore',
      queryParameters: {'q': controller.text.trim()},
    ).toString(),
  );
  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onSubmitted: (_) => search(),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search doctors, specialties, hospitals…',
              hintStyle: TextStyle(fontSize: 11),
              prefixIcon: Icon(CupertinoIcons.search, size: 19),
              fillColor: Colors.transparent,
            ),
          ),
        ),
        IconButton.filled(
          onPressed: search,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.tealDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(CupertinoIcons.arrow_right, size: 19),
          tooltip: 'Search care',
        ),
      ],
    ),
  );
}

class _Specialties extends ConsumerWidget {
  const _Specialties();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names =
        ref
            .watch(patientRepositoryProvider)
            .doctors
            .where((d) => d.active)
            .map((d) => d.specialty)
            .toSet()
            .toList()
          ..sort();
    final items = [for (final name in names) (name, 0xFFE4F0EB)];
    if (items.isEmpty) {
      return const Text(
        'Specialties will appear as hospitals add their doctors.',
      );
    }
    return LayoutBuilder(
      builder: (context, c) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final item in items)
            SizedBox(
              width:
                  (c.maxWidth - (c.maxWidth > 550 ? 50 : 20)) /
                  (c.maxWidth > 550 ? 6 : 3),
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.go(
                    Uri(
                      path: '/explore',
                      queryParameters: {'specialty': item.$1},
                    ).toString(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                      horizontal: 3,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 43,
                          height: 43,
                          decoration: BoxDecoration(
                            color: Color(item.$2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            specialtyIcon(item.$1),
                            size: 22,
                            color: AppColors.tealDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.$1,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontSize: 9),
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.appointment, required this.doctor});
  final Appointment appointment;
  final Doctor doctor;
  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Tag(
              appointment.hospitalId.isEmpty
                  ? 'Upcoming'
                  : appointment.statusLabel,
            ),
            Text(
              appointment.hospitalId.isEmpty ? 'DEMO VISIT' : 'YOUR VISIT',
              style: TextStyle(
                fontSize: 8,
                color: AppColors.muted,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            DoctorAvatar(doctor, size: 48, radius: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.name,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(doctor.specialty, style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 19),
        Divider(color: Theme.of(context).dividerColor),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(
              CupertinoIcons.calendar,
              size: 16,
              color: AppColors.teal,
            ),
            const SizedBox(width: 9),
            Text(
              DateFormat('EEE, d MMM').format(appointment.date),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 11),
            ),
            const Spacer(),
            Text(
              appointment.slot,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(
              CupertinoIcons.location,
              size: 16,
              color: AppColors.muted,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                doctor.hospital,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => context.push('/appointment/${appointment.id}'),
            child: const Text(
              'View appointment',
              style: TextStyle(fontSize: 11),
            ),
          ),
        ),
      ],
    ),
  );
}

class _QueueShortcut extends StatelessWidget {
  const _QueueShortcut();
  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.all(21),
    color: const Color(0xFF183D3B),
    border: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              CupertinoIcons.waveform_path,
              color: Color(0xFF8CD2BE),
              size: 22,
            ),
            Spacer(),
            Tag('QUEUE PREVIEW', color: Color(0xFFBCE9D6)),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Less waiting.\nMore living.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w600,
            height: 1.2,
            letterSpacing: -.7,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'See how your live queue will work, before your next visit.',
          style: TextStyle(color: Color(0xFFB0CBC4), fontSize: 11, height: 1.8),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => context.push('/queue'),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFFBCE9D6),
            padding: EdgeInsets.zero,
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Explore the queue', style: TextStyle(fontSize: 11)),
              SizedBox(width: 12),
              Icon(CupertinoIcons.arrow_right, size: 15),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CareNote extends StatelessWidget {
  const _CareNote();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(CupertinoIcons.sun_max, color: Color(0xFFA47B36), size: 20),
            SizedBox(width: 9),
            Text(
              'A LITTLE REMINDER',
              style: TextStyle(
                fontSize: 9,
                letterSpacing: 1.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Make the most of your visit.',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 8),
        const Text(
          'Jot down your questions and bring a list of any medicines you take. Small steps make conversations easier.',
          style: TextStyle(fontSize: 11, height: 1.9),
        ),
      ],
    ),
  );
}

class _HospitalPreview extends StatelessWidget {
  const _HospitalPreview({required this.hospital});
  final Hospital hospital;
  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.all(18),
    child: Row(
      children: [
        const IconTile(CupertinoIcons.building_2_fill, size: 54),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hospital.name,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                '${hospital.area}  ·  ${hospital.specialties.length} departments',
                style: const TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => context.go('/explore?hospital=${hospital.id}'),
          icon: const Icon(CupertinoIcons.arrow_up_right, size: 18),
          tooltip: 'View hospital doctors',
        ),
      ],
    ),
  );
}
