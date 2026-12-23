import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';

class ServerNotificationsScreen extends ConsumerWidget {
  const ServerNotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates = ref.watch(workspaceProvider('notifications'));
    final session = ref.watch(sessionProvider).asData!.value!;
    return DetailLayout(
      title: 'Your care updates',
      child: updates.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => const EmptyState(
          title: 'Could not load updates',
          message: 'Reconnect and try again.',
        ),
        data: (records) {
          final list = [...records]
            ..sort(
              (a, b) => (b.date('createdAt') ?? DateTime(2000)).compareTo(
                a.date('createdAt') ?? DateTime(2000),
              ),
            );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Appointment and queue activity updates appear here automatically.',
              ),
              const SizedBox(height: 24),
              if (list.isEmpty)
                const EmptyState(
                  title: 'All quiet for now',
                  message: 'Your next care update will appear here.',
                  icon: CupertinoIcons.bell,
                ),
              for (final n in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Surface(
                    padding: const EdgeInsets.all(14),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: IconTile(
                        n.data['read'] == true
                            ? CupertinoIcons.bell
                            : CupertinoIcons.bell_fill,
                      ),
                      title: Text(
                        n.string('message'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontSize: 13),
                      ),
                      subtitle: Text(n.string('type').replaceAll('_', ' ')),
                      trailing: IconButton(
                        tooltip: n.data['read'] == true ? 'Read' : 'Mark read',
                        icon: Icon(
                          n.data['read'] == true
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.circle,
                          size: 20,
                        ),
                        onPressed: () async {
                          try {
                            await FirebaseFirestore.instance
                                .doc('notifications/${n.id}')
                                .update({'read': true});
                          } catch (_) {
                            if (context.mounted) {
                              showFeedback(
                                context,
                                'Could not update this notification.',
                              );
                            }
                          }
                        },
                      ),
                      onTap: () {
                        final id = n.string('appointmentId');
                        if (id.isNotEmpty) {
                          context.push(
                            session.role == UserRole.patient
                                ? '/appointment/$id'
                                : '/staff/appointments',
                          );
                        }
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
