import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/patient/presentation/patient_controller.dart';
import '../../features/authentication/presentation/auth_controller.dart';
import 'ui.dart';

class RepositoryGate extends ConsumerWidget {
  const RepositoryGate({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(patientControllerProvider);
    final repo = ref.watch(patientRepositoryProvider);
    if (repo.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (repo.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(
            title: 'Let’s reconnect.',
            message: repo.error!,
            action: 'Retry',
            onAction: () => ref.read(authRevisionProvider.notifier).refresh(),
          ),
        ),
      );
    }
    return Column(
      children: [
        if (repo.isRemote && repo.fromCache)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.primary.withValues(alpha: .08),
            padding: const EdgeInsets.all(10),
            child: const Text(
              'Showing cached data. Changes require server confirmation.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11),
            ),
          ),
        Expanded(child: child),
      ],
    );
  }
}
