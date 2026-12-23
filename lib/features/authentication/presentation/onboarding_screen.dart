import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../core/widgets/ui.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int page = 0;
  final pages = const [
    (
      CupertinoIcons.heart,
      'Good care.\nMade simple.',
      'Find the right specialist across hospitals, all in one thoughtful space.',
    ),
    (
      CupertinoIcons.calendar,
      'A time that\nworks for you.',
      'Choose a doctor, find an available time, and keep your appointments together.',
    ),
    (
      CupertinoIcons.waveform_path,
      'Less waiting.\nMore living.',
      'Check in at your hospital and follow your place in the queue as it changes.',
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final p = pages[page];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandMark(),
                  const SizedBox(height: 48),
                  Surface(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: .08),
                    child: SizedBox(
                      height: 210,
                      width: double.infinity,
                      child: Center(child: IconTile(p.$1, size: 110)),
                    ),
                  ),
                  const SizedBox(height: 34),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      p.$2,
                      key: ValueKey(page),
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(p.$3, style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 30),
                  Row(
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(right: 6),
                          width: i == page ? 24 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == page
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).dividerColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => page == 2
                          ? context.go('/welcome')
                          : setState(() => page++),
                      child: Text(page == 2 ? 'Get started' : 'Continue'),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Already have an account? Sign in'),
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
