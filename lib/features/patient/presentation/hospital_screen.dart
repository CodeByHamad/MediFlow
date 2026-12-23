import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/ui.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../hospitals/presentation/hospital_images.dart';

class HospitalScreen extends ConsumerWidget {
  const HospitalScreen({super.key, required this.id});
  final String id;
  Future<void> open(BuildContext context, Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          context.mounted) {
        showFeedback(
          context,
          'No compatible app is available to open this link.',
        );
      }
    } catch (_) {
      if (context.mounted) {
        showFeedback(context, 'Could not open this link.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => DetailLayout(
    title: 'Care, close to home.',
    child: ref
        .watch(hospitalDetailsProvider(id))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => const EmptyState(
            title: 'Hospital unavailable',
            message: 'Check your connection and try again.',
          ),
          data: (h) {
            if (h == null) {
              return const EmptyState(
                title: 'Hospital not found',
                message: 'Return to Explore to find a hospital.',
              );
            }
            return Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HospitalImages(
                    hospitalId: h.id,
                    paths: List<String>.from(
                      h.data['imagePaths'] as List? ?? [],
                    ),
                  ),
                  const IconTile(CupertinoIcons.building_2_fill, size: 70),
                  const SizedBox(height: 24),
                  Text(
                    h.string('name'),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(h.string('area')),
                  const SizedBox(height: 24),
                  Text(
                    h.string('description'),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  const SectionHeading('At your service'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in h.data['facilities'] as List? ?? [])
                        Tag('$f'),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('Consultation hours: ${h.string('hours')}'),
                  const SizedBox(height: 12),
                  Text('Contact: ${h.string('phone')}'),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton(
                        onPressed: () => context.go('/explore?hospital=$id'),
                        child: const Text('Find hospital doctors'),
                      ),
                      if (h.data['latitude'] != null &&
                          h.data['longitude'] != null)
                        OutlinedButton.icon(
                          onPressed: () => open(
                            context,
                            Uri.https('www.google.com', '/maps/search/', {
                              'api': '1',
                              'query':
                                  '${h.data['latitude']},${h.data['longitude']}',
                            }),
                          ),
                          icon: const Icon(CupertinoIcons.map, size: 18),
                          label: const Text('View on Google Maps'),
                        ),
                      if (h.string('phone').isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => open(
                            context,
                            Uri(
                              scheme: 'tel',
                              path: h.string('phone').replaceAll(' ', ''),
                            ),
                          ),
                          icon: const Icon(CupertinoIcons.phone, size: 18),
                          label: const Text('Contact hospital'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
  );
}
