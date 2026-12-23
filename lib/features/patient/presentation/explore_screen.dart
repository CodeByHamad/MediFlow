import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/ui.dart';
import 'patient_controller.dart';
import 'widgets/doctor_card.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({
    super.key,
    this.specialty,
    this.query,
    this.hospitalId,
    this.tab,
  });
  final String? specialty, query, hospitalId, tab;
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late TextEditingController search;
  String specialty = 'All', hospital = 'All';
  bool showHospitals = false, affordable = false;
  bool todayOnly = false;
  Position? location;
  bool locating = false;
  @override
  void initState() {
    super.initState();
    search = TextEditingController(text: widget.query ?? '');
    specialty = widget.specialty ?? 'All';
    hospital = widget.hospitalId ?? 'All';
    showHospitals = widget.tab == 'hospitals';
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      search.text = widget.query ?? '';
    }
    if (oldWidget.specialty != widget.specialty) {
      specialty = widget.specialty ?? 'All';
    }
    if (oldWidget.hospitalId != widget.hospitalId) {
      hospital = widget.hospitalId ?? 'All';
    }
    if (oldWidget.tab != widget.tab) {
      showHospitals = widget.tab == 'hospitals';
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    if (hospital != 'All' && !repo.hospitals.any((h) => h.id == hospital)) {
      hospital = 'All';
    }
    final term = search.text.trim().toLowerCase();
    final todayAvailability = todayOnly && repo.isRemote
        ? ref.watch(availableTodayProvider)
        : const AsyncData<Set<String>>({});
    final availableDoctors = todayAvailability.asData?.value ?? <String>{};
    final doctors = repo.doctors
        .where(
          (d) =>
              d.active &&
              (!todayOnly || availableDoctors.contains(d.id)) &&
              (specialty == 'All' || d.specialty == specialty) &&
              (hospital == 'All' || d.hospitalId == hospital) &&
              (!affordable || (d.currency == 'PKR' && d.fee <= 2000)) &&
              '${d.name} ${d.hospital} ${d.specialty}'.toLowerCase().contains(
                term,
              ),
        )
        .toList();
    final hospitals = repo.hospitals
        .where(
          (h) => '${h.name} ${h.area} ${h.specialties.join(' ')}'
              .toLowerCase()
              .contains(term),
        )
        .toList();
    if (location != null) {
      double distance(h) => h.latitude == null || h.longitude == null
          ? double.infinity
          : Geolocator.distanceBetween(
              location!.latitude,
              location!.longitude,
              h.latitude!,
              h.longitude!,
            );
      hospitals.sort((a, b) => distance(a).compareTo(distance(b)));
    }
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
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PageIntro(
                  'Find your kind of care.',
                  'Good health starts with the right connection.',
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Doctors'),
                      icon: Icon(CupertinoIcons.heart_circle, size: 17),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Hospitals'),
                      icon: Icon(CupertinoIcons.building_2_fill, size: 17),
                    ),
                  ],
                  selected: {showHospitals},
                  onSelectionChanged: (v) =>
                      setState(() => showHospitals = v.first),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: showHospitals
                        ? 'Search hospital or area'
                        : 'Doctor, specialty, or hospital',
                    prefixIcon: const Icon(CupertinoIcons.search, size: 20),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => setState(() => search.clear()),
                            icon: const Icon(CupertinoIcons.xmark_circle_fill),
                            tooltip: 'Clear search',
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                if (!showHospitals) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in [
                          'All',
                          ...repo.doctors.map((d) => d.specialty).toSet(),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(s),
                              selected: specialty == s,
                              onSelected: (_) => setState(() => specialty = s),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 310),
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(hospital),
                          isExpanded: true,
                          initialValue:
                              repo.hospitals.any((h) => h.id == hospital)
                              ? hospital
                              : 'All',
                          decoration: const InputDecoration(
                            labelText: 'Hospital',
                            prefixIcon: Icon(
                              CupertinoIcons.building_2_fill,
                              size: 18,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'All',
                              child: Text('All hospitals'),
                            ),
                            ...repo.hospitals.map(
                              (h) => DropdownMenuItem(
                                value: h.id,
                                child: Text(
                                  h.name,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => hospital = v ?? 'All'),
                        ),
                      ),
                      FilterChip(
                        label: const Text('PKR 2,000 or less'),
                        selected: affordable,
                        onSelected: (v) => setState(() => affordable = v),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          search.clear();
                          specialty = 'All';
                          hospital = 'All';
                          affordable = false;
                        }),
                        child: const Text('Reset filters'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '${doctors.length} ${doctors.length == 1 ? 'specialist' : 'specialists'} in the care network',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (repo.isRemote)
                    FilterChip(
                      label: const Text('Available today'),
                      selected: todayOnly,
                      onSelected: (v) => setState(() => todayOnly = v),
                    ),
                  if (todayOnly && todayAvailability.isLoading)
                    const LinearProgressIndicator(),
                  if (todayOnly && todayAvailability.hasError)
                    const Text(
                      'Could not load today’s availability. Check your connection.',
                    ),
                  const SizedBox(height: 16),
                  if (doctors.isEmpty)
                    const EmptyState(
                      title: 'No specialists found',
                      message: 'Doctors will appear as hospitals add their profiles. If you applied filters, try a wider search.',
                      icon: CupertinoIcons.search,
                    )
                  else
                    LayoutBuilder(
                      builder: (context, c) {
                        final columns = c.maxWidth > 920
                            ? 3
                            : c.maxWidth > 570
                            ? 2
                            : 1;
                        return Wrap(
                          spacing: 18,
                          runSpacing: 18,
                          children: [
                            for (final d in doctors)
                              SizedBox(
                                width:
                                    (c.maxWidth - (columns - 1) * 18) / columns,
                                child: DoctorCard(doctor: d),
                              ),
                          ],
                        );
                      },
                    ),
                ] else ...[
                  const Text('Hospitals in the care network'),
                  if (repo.isRemote) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: locating
                          ? null
                          : () async {
                              setState(() => locating = true);
                              try {
                                if (!await Geolocator.isLocationServiceEnabled()) {
                                  throw StateError(
                                    'Turn on location services to sort nearby hospitals.',
                                  );
                                }
                                var permission =
                                    await Geolocator.checkPermission();
                                if (permission == LocationPermission.denied) {
                                  permission =
                                      await Geolocator.requestPermission();
                                }
                                if ([
                                  LocationPermission.denied,
                                  LocationPermission.deniedForever,
                                ].contains(permission)) {
                                  throw StateError(
                                    'Location permission was not granted. You can still search by area.',
                                  );
                                }
                                final position =
                                    await Geolocator.getCurrentPosition()
                                        .timeout(const Duration(seconds: 15));
                                if (mounted) {
                                  setState(() => location = position);
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  showFeedback(
                                    context,
                                    e is StateError ? e.message.toString() : 'Could not get your location. You can search by area instead.',
                                  );
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => locating = false);
                                }
                              }
                            },
                      icon: const Icon(CupertinoIcons.location, size: 17),
                      label: Text(
                        locating
                            ? 'Finding your location…'
                            : 'Sort by distance from me',
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (hospitals.isEmpty)
                    const EmptyState(
                      title: 'No hospitals found',
                      message: 'Try a different hospital name or area.',
                      icon: CupertinoIcons.search,
                    ),
                  for (final h in hospitals)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Surface(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const IconTile(
                                  CupertinoIcons.building_2_fill,
                                  size: 54,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        h.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(h.area),
                                      if (location != null &&
                                          h.latitude != null &&
                                          h.longitude != null)
                                        Text(
                                          '${(Geolocator.distanceBetween(location!.latitude, location!.longitude, h.latitude!, h.longitude!) / 1000).toStringAsFixed(1)} km straight-line distance',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Text(h.description),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [for (final s in h.specialties) Tag(s)],
                            ),
                            const SizedBox(height: 18),
                            Text(
                              repo.isRemote
                                  ? 'Consultations: ${h.hours}\nFacilities: ${h.facilities.join(' · ')}'
                                  : 'Consultations: Mon–Sat, 9 AM–4 PM\nFacilities: Pharmacy · Diagnostics · Accessible entrance',
                              style: TextStyle(height: 1.8),
                            ),
                            const SizedBox(height: 20),
                            OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  hospital = h.id;
                                  specialty = 'All';
                                  search.clear();
                                  showHospitals = false;
                                });
                              },
                              icon: const Icon(
                                CupertinoIcons.heart_circle,
                                size: 17,
                              ),
                              label: const Text('Explore hospital doctors'),
                            ),
                            if (repo.isRemote)
                              TextButton.icon(
                                onPressed: () =>
                                    context.push('/hospital/${h.id}'),
                                icon: const Icon(CupertinoIcons.map, size: 17),
                                label: const Text('Details, contact & map'),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
