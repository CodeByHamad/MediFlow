import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../patient/presentation/patient_controller.dart';
import 'live_queue_screen.dart';

import '../../../core/widgets/ui.dart';

class QueueScreen extends ConsumerStatefulWidget {
  const QueueScreen({super.key});
  @override
  ConsumerState<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends ConsumerState<QueueScreen> {
  int serving = 12;
  final int token = 15;
  DateTime updated = DateTime.now();
  @override
  Widget build(BuildContext context) {
    if (ref.watch(patientRepositoryProvider).isRemote) {
      return const LiveQueueScreen();
    }
    final ahead = (token - serving - 1).clamp(0, 10);
    final yourTurn = serving == token;
    return DetailLayout(
      title: 'A little more time for you',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Tag(
            'Interactive simulation · Not a live hospital queue',
            icon: CupertinoIcons.info_circle,
          ),
          const SizedBox(height: 24),
          Surface(
            child: Column(
              children: [
                const IconTile(CupertinoIcons.waveform_path, size: 60),
                const SizedBox(height: 20),
                Text(
                  'Evergreen Medical Center',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 7),
                const Text(
                  'Dr. Omar Ahmed · Cardiology · Fictional session',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                Text(
                  yourTurn ? 'IT’S YOUR DEMO TURN' : 'YOUR DEMO TOKEN',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 2,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'A-015',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontSize: 65,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -3,
                  ),
                ),
                const SizedBox(height: 15),
                Tag(
                  yourTurn ? 'Ready for consultation' : 'In the waiting queue',
                ),
                const SizedBox(height: 30),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 40,
                  runSpacing: 22,
                  children: [
                    _Metric(
                      'A-${serving.toString().padLeft(3, '0')}',
                      'Currently serving',
                    ),
                    _Metric('$ahead', 'Patients ahead'),
                    _Metric(
                      yourTurn ? 'Now' : '~${(token - serving) * 15} min',
                      'Estimated wait',
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (serving - 11) / 4,
                    minHeight: 7,
                    backgroundColor: Theme.of(context).dividerColor,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Simulation updated ${DateFormat('h:mm:ss a').format(updated)}',
                  style: const TextStyle(fontSize: 11),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Estimate uses 15 minutes per remaining consultation, including the consultation in progress. Actual waiting times can vary.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, height: 1.8),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Try the experience'),
                const Text(
                  'Advance the fictional session to see how your token, progress, and estimated wait change. This control is available only in this local simulation.',
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: serving >= token
                          ? null
                          : () => setState(() {
                              serving++;
                              updated = DateTime.now();
                            }),
                      icon: const Icon(CupertinoIcons.forward, size: 17),
                      label: const Text('Simulate next patient'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        serving = 12;
                        updated = DateTime.now();
                      }),
                      child: const Text('Reset preview'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 7),
      Text(label, style: const TextStyle(fontSize: 11)),
    ],
  );
}
