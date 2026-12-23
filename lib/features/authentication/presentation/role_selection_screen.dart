import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../core/widgets/ui.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});
  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String selected = 'patient';
  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandMark(),
                  const SizedBox(height: 40),
                  const Tag('ONE PLATFORM. CONNECTED CARE.'),
                  const SizedBox(height: 16),
                  Text(
                    'How will you use\nMediFlow?',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Choose your space. We’ll tailor the experience to you.',
                  ),
                  const SizedBox(height: 28),
                  for (final item in const [
                    (
                      'patient',
                      'I’m a patient',
                      'Find specialists and manage your visits.',
                      CupertinoIcons.heart,
                    ),
                    (
                      'hospital',
                      'I represent a hospital',
                      'Bring your team, appointments and care together.',
                      CupertinoIcons.building_2_fill,
                    ),
                    (
                      'doctor',
                      'I’m a doctor',
                      'Join your hospital and organize your consultations.',
                      CupertinoIcons.person_crop_rectangle,
                    ),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: BorderSide(
                            color: selected == item.$1
                                ? primary
                                : Theme.of(context).dividerColor,
                            width: selected == item.$1 ? 1.8 : 1,
                          ),
                        ),
                        child: InkWell(
                          onTap: () => setState(() => selected = item.$1),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                IconTile(item.$4),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.$2,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        item.$3,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(
                                  selected == item.$1
                                      ? CupertinoIcons.checkmark_circle_fill
                                      : CupertinoIcons.circle,
                                  color: selected == item.$1
                                      ? primary
                                      : Theme.of(context).dividerColor,
                                  size: 23,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.go('/register?role=$selected'),
                      child: const Text('Create an account'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: () => context.go('/login?role=$selected'),
                      child: const Text('Already registered? Sign in'),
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
