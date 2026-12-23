import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../core/services/environment.dart';
import '../../../core/widgets/ui.dart';
import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';

class StaffShell extends ConsumerWidget {
  const StaffShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).asData?.value;
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final admin = session.role == UserRole.admin;
    final items = admin
        ? const [
            ('/staff', 'Dashboard', CupertinoIcons.square_grid_2x2),
            ('/staff/doctors', 'Doctors', CupertinoIcons.person_2),
            ('/staff/appointments', 'Visits', CupertinoIcons.calendar),
            (
              '/staff/departments',
              'Departments',
              CupertinoIcons.building_2_fill,
            ),
            ('/staff/more', 'More', CupertinoIcons.ellipsis_circle),
          ]
        : const [
            ('/staff', 'Dashboard', CupertinoIcons.square_grid_2x2),
            ('/staff/appointments', 'Visits', CupertinoIcons.calendar),
            ('/staff/schedule', 'Schedule', CupertinoIcons.clock),
            ('/staff/queue', 'Queue', CupertinoIcons.waveform_path),
            ('/profile', 'Profile', CupertinoIcons.person),
          ];
    final selected = items.indexWhere((i) => i.$1 == path);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    if (MediaQuery.sizeOf(context).isEmpty) {
      return const SizedBox.shrink();
    }
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const BrandMark(compact: true),
            if (MediaQuery.sizeOf(context).width > 650) ...[
              const SizedBox(width: 20),
              Tag(admin ? 'Hospital administration' : 'Doctor workspace'),
            ],
          ],
        ),
        actions: [
          if (MediaQuery.sizeOf(context).width > 600) Tag(Environment.label),
          IconButton(
            onPressed: () => context.push('/notifications'),
            icon: const Icon(CupertinoIcons.bell),
            tooltip: 'Notifications',
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (route) async {
              if (route == 'logout') {
                try {
                  await AuthService.signOut();
                } catch (error) {
                  if (context.mounted) {
                    showFeedback(context, friendlyError(error));
                  }
                }
              } else {
                context.go(route);
              }
            },
            itemBuilder: (_) => [
              if (admin) ...[
                const PopupMenuItem(
                  value: '/staff/check-in',
                  child: Text('QR check-in'),
                ),
                const PopupMenuItem(
                  value: '/staff/hospital',
                  child: Text('Hospital settings'),
                ),
                const PopupMenuItem(
                  value: '/staff/analytics',
                  child: Text('Analytics'),
                ),
              ],
              const PopupMenuItem(
                value: '/profile',
                child: Text('Profile & preferences'),
              ),
              const PopupMenuItem(value: 'logout', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              Container(
                width: 220,
                padding: const EdgeInsets.all(16),
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            selected: path == item.$1,
                            selectedTileColor: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: .09),
                            leading: Icon(item.$3, size: 20),
                            title: Text(
                              item.$2,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onTap: () => context.go(item.$1),
                          ),
                        ),
                      if (admin) ...[
                        ListTile(
                          leading: const Icon(
                            CupertinoIcons.qrcode_viewfinder,
                            size: 20,
                          ),
                          title: const Text(
                            'Check-in',
                            style: TextStyle(fontSize: 12),
                          ),
                          onTap: () => context.go('/staff/check-in'),
                        ),
                        ListTile(
                          leading: const Icon(
                            CupertinoIcons.chart_bar,
                            size: 20,
                          ),
                          title: const Text(
                            'Analytics',
                            style: TextStyle(fontSize: 12),
                          ),
                          onTap: () => context.go('/staff/analytics'),
                        ),
                        ListTile(
                          leading: const Icon(
                            CupertinoIcons.settings,
                            size: 20,
                          ),
                          title: const Text(
                            'Hospital',
                            style: TextStyle(fontSize: 12),
                          ),
                          onTap: () => context.go('/staff/hospital'),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        session.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        Environment.label,
                        style: const TextStyle(fontSize: 11),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            Expanded(child: child),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: selected < 0
                  ? admin
                        ? 4
                        : 0
                  : selected,
              onDestinationSelected: (i) => context.go(items[i].$1),
              destinations: items
                  .map(
                    (i) => NavigationDestination(
                      icon: Icon(i.$3, size: 20),
                      label: i.$2,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}
