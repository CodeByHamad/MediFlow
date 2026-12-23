import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../authentication/domain/app_session.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../patient/presentation/patient_controller.dart';
import '../../patient/data/firestore_repository.dart';
import '../../hospital_admin/presentation/workspace_providers.dart';
import '../../hospital_admin/presentation/workspace_widgets.dart';

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key, this.doctorId});
  final String? doctorId;
  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  String? doctorId, loaded;
  Set<int> days = {1, 2, 3, 4, 5, 6};
  Set<String> leave = {};
  int start = 540, end = 960, duration = 30, breakStart = 720, breakEnd = 780;
  bool busy = false;
  @override
  void didUpdateWidget(covariant ScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.doctorId != widget.doctorId) {
      doctorId = widget.doctorId;
      loaded = null;
    }
  }

  Future<void> chooseTime(int current, void Function(int) apply) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (time != null) {
      setState(() => apply(time.hour * 60 + time.minute));
    }
  }

  String label(int minute) =>
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);
  @override
  Widget build(BuildContext context) {
    ref.watch(patientControllerProvider);
    final session = ref.watch(sessionProvider).asData!.value!;
    final repo = ref.watch(patientRepositoryProvider);
    final records = ref.watch(workspaceProvider('doctor_schedules'));
    if (repo.doctors.isEmpty) {
      return const WorkspacePage(
        title: 'Doctor availability',
        subtitle: 'Working hours and appointment times for your hospital.',
        children: [
          EmptyState(
            title: 'Add a doctor first',
            message: 'Create or approve a doctor profile from Doctors, then return here to set their availability.',
          ),
        ],
      );
    }
    if (session.role == UserRole.doctor) {
      doctorId = session.doctorId;
    }
    if (doctorId != null && !repo.doctors.any((d) => d.id == doctorId)) {
      doctorId = null;
      loaded = null;
    }
    doctorId ??= session.role == UserRole.doctor
        ? session.doctorId
        : widget.doctorId ?? repo.doctors.firstOrNull?.id;
    final record = records.asData?.value
        .where((r) => r.id == doctorId)
        .firstOrNull;
    if (loaded != doctorId && records.hasValue) {
      loaded = doctorId;
      if (record != null) {
        days = Set<int>.from(record.data['days'] as List);
        leave = Set<String>.from(record.data['leaveDates'] as List? ?? []);
        start = record.integer('startMinute', 540);
        end = record.integer('endMinute', 960);
        duration = record.integer('duration', 30);
        breakStart = record.integer('breakStart', 720);
        breakEnd = record.integer('breakEnd', 780);
      } else {
        days = {1, 2, 3, 4, 5, 6};
        leave = {};
        start = 540;
        end = 960;
        duration = 30;
        breakStart = 720;
        breakEnd = 780;
      }
    }
    return WorkspacePage(
      title: 'Make room for good care.',
      subtitle: 'Working hours, breaks, and leave · Pakistan time (PKT). Existing bookings are protected.',
      children: [
        if (session.role == UserRole.admin) ...[
          DropdownButtonFormField<String>(
            initialValue: doctorId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Doctor'),
            items: repo.doctors
                .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name)))
                .toList(),
            onChanged: busy ? null : (v) => setState(() => doctorId = v),
          ),
          const SizedBox(height: 20),
        ],
        if (records.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (records.hasError)
          const EmptyState(
            title: 'Could not load schedule',
            message: 'Reconnect and try again.',
          )
        else
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading('Working days'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < 7; i++)
                      FilterChip(
                        label: Text(
                          ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][i],
                        ),
                        selected: days.contains(i),
                        onSelected: busy
                            ? null
                            : (v) => setState(
                                () => v ? days.add(i) : days.remove(i),
                              ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => chooseTime(start, (v) => start = v),
                      icon: const Icon(CupertinoIcons.sunrise, size: 18),
                      label: Text('Start ${label(start)}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => chooseTime(end, (v) => end = v),
                      icon: const Icon(CupertinoIcons.sunset, size: 18),
                      label: Text('End ${label(end)}'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                DropdownButtonFormField<int>(
                  key: ValueKey('$doctorId-$duration'),
                  initialValue: duration,
                  decoration: const InputDecoration(
                    labelText: 'Consultation duration',
                  ),
                  items: [
                    for (final d in [15, 20, 30, 45, 60])
                      DropdownMenuItem(value: d, child: Text('$d minutes')),
                  ],
                  onChanged: busy ? null : (v) => setState(() => duration = v!),
                ),
                const SizedBox(height: 24),
                const SectionHeading('A little breathing room'),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => chooseTime(breakStart, (v) => breakStart = v),
                      child: Text('Break from ${label(breakStart)}'),
                    ),
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => chooseTime(breakEnd, (v) => breakEnd = v),
                      child: Text('Break until ${label(breakEnd)}'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Set identical break times for no break. A session can be at most 12 hours.',
                  style: TextStyle(fontSize: 11),
                ),
                const SizedBox(height: 24),
                SectionHeading(
                  'Unavailable dates',
                  action: 'Add date',
                  onTap: busy
                      ? null
                      : () async {
                          final date = await showDatePicker(
                            context: context,
                            firstDate: careDateToday(),
                            lastDate: careDateToday().add(
                              const Duration(days: 180),
                            ),
                            initialDate: careDateToday().add(
                              const Duration(days: 1),
                            ),
                          );
                          if (date != null) {
                            setState(
                              () => leave.add(
                                DateFormat('yyyy-MM-dd').format(date),
                              ),
                            );
                          }
                        },
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final date in leave)
                      InputChip(
                        label: Text(date),
                        onDeleted: busy
                            ? null
                            : () => setState(() => leave.remove(date)),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Saving generates available slots for the next 14 days. Changes that would invalidate a reserved slot are rejected by the server.',
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy || doctorId == null
                      ? null
                      : () async {
                          setState(() => busy = true);
                          await performAction(
                            context,
                            'saveSchedule',
                            {
                              'doctorId': doctorId,
                              'schedule': {
                                'days': days.toList(),
                                'startMinute': start,
                                'endMinute': end,
                                'duration': duration,
                                'breakStart': breakStart,
                                'breakEnd': breakEnd,
                                'leaveDates': leave.toList(),
                              },
                            },
                            success: 'Schedule saved and appointment slots generated.',
                          );
                          if (mounted) {
                            setState(() => busy = false);
                          }
                        },
                  child: Text(
                    busy ? 'Saving schedule…' : 'Save & generate slots',
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
