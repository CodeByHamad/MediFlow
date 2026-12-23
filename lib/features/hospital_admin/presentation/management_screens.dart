import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import '../../authentication/presentation/auth_controller.dart';
import 'workspace_providers.dart';
import 'workspace_widgets.dart';
import '../../hospitals/presentation/hospital_images.dart';

class DepartmentManagementScreen extends ConsumerWidget {
  const DepartmentManagementScreen({super.key});
  Future<void> edit(BuildContext context, CloudRecord? record) async {
    final data = await editRecord(
      context,
      title: record == null ? 'New department' : 'Edit department',
      fields: [
        FormFieldSpec(
          'name',
          'Department name',
          initial: record?.string('name') ?? '',
        ),
      ],
      active: record?.data['active'] as bool? ?? true,
    );
    if (data != null && context.mounted) {
      await performAction(context, 'manageDepartment', {
        ...data,
        if (record != null) 'departmentId': record.id,
      });
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(workspaceProvider('departments'));
    return WorkspacePage(
      title: 'Departments, connected.',
      subtitle: 'Organize care teams in your hospital.',
      children: [
        FilledButton.icon(
          onPressed: () => edit(context, null),
          icon: const Icon(CupertinoIcons.plus, size: 18),
          label: const Text('Add department'),
        ),
        const SizedBox(height: 22),
        records.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => const EmptyState(
            title: 'Could not load departments',
            message: 'Check your connection and try again.',
          ),
          data: (list) => Column(
            children: [
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Surface(
                    padding: const EdgeInsets.all(12),
                    child: ListTile(
                      leading: IconTile(specialtyIcon(r.string('name'))),
                      title: Text(r.string('name')),
                      subtitle: Text(
                        r.data['active'] == true
                            ? 'Active department'
                            : 'Inactive department',
                      ),
                      trailing: IconButton(
                        onPressed: () => edit(context, r),
                        icon: const Icon(CupertinoIcons.pencil),
                        tooltip: 'Edit department',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class DoctorManagementScreen extends ConsumerStatefulWidget {
  const DoctorManagementScreen({super.key});
  @override
  ConsumerState<DoctorManagementScreen> createState() =>
      _DoctorManagementScreenState();
}

class _DoctorManagementScreenState
    extends ConsumerState<DoctorManagementScreen> {
  String search = '';
  Future<void> edit(
    BuildContext context,
    WidgetRef ref,
    CloudRecord? record, {
    bool approve = false,
  }) async {
    final departments =
        ref
            .read(workspaceProvider('departments'))
            .asData
            ?.value
            .where((r) => r.data['active'] == true)
            .toList() ??
        [];
    if (departments.isEmpty) {
      showFeedback(context, 'Create an active department first.');
      return;
    }
    final data = await editRecord(
      context,
      title: approve
          ? 'Approve doctor profile'
          : record == null
          ? Environment.firestorePatientBackend
                ? 'Add doctor profile'
                : 'Provision doctor account'
          : 'Edit doctor',
      fields: [
        FormFieldSpec(
          'name',
          'Doctor name',
          initial: record?.string('name') ?? '',
        ),
        if (record == null && !Environment.firestorePatientBackend)
          const FormFieldSpec('email', 'Account email'),
        FormFieldSpec(
          'qualifications',
          'Qualifications',
          initial: record?.string('qualifications') ?? '',
          required: false,
        ),
        FormFieldSpec(
          'fee',
          'Consultation fee',
          initial: '${record?.integer('fee') ?? 2000}',
          number: true,
        ),
        FormFieldSpec(
          'currency',
          'Currency code',
          initial: record?.string('currency', 'PKR') ?? 'PKR',
        ),
        FormFieldSpec(
          'experience',
          'Experience in years',
          initial: '${record?.integer('experience') ?? 1}',
          number: true,
        ),
        FormFieldSpec(
          'bio',
          'Public biography',
          initial: record?.string('bio') ?? '',
          lines: 3,
        ),
      ],
      choices: {for (final d in departments) d.id: d.string('name')},
      choiceLabel: 'Department',
      choiceKey: 'departmentId',
      selected: departments.any((d) => d.id == record?.string('departmentId'))
          ? record?.string('departmentId')
          : null,
      active: record?.data['active'] as bool? ?? true,
    );
    if (data != null && context.mounted) {
      await performAction(
        context,
        approve ? 'approveDoctor' : 'manageDoctor',
        {...data, if (record != null) 'doctorId': record.id},
        success: approve
            ? 'Doctor approved. Their hospital workspace is now available.'
            : record == null && Environment.firestorePatientBackend
            ? 'Doctor profile created. Add working hours to make appointment times available.'
            : record == null
            ? 'Doctor account created. The doctor can use Forgot password to set a password.'
            : 'Doctor updated.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(workspaceProvider('departments'));
    final doctors = ref.watch(workspaceProvider('doctors'));
    final requests =
        ref
            .watch(workspaceProvider('doctor_requests'))
            .asData
            ?.value
            .where((r) => r.string('status') == 'pending')
            .toList() ??
        <CloudRecord>[];
    return WorkspacePage(
      title: 'The people behind the care.',
      subtitle: 'Your specialists, departments and availability, together in one place.',
      children: [
        FilledButton.icon(
          onPressed: () => edit(context, ref, null),
          icon: const Icon(CupertinoIcons.plus, size: 18),
          label: const Text('Add doctor'),
        ),
        const SizedBox(height: 24),
        if (requests.isNotEmpty) ...[
          SectionHeading('${requests.length} doctors waiting for approval'),
          for (final r in requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Tag('NEW JOIN REQUEST'),
                    const SizedBox(height: 12),
                    Text(
                      r.string('name'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(r.string('email')),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => edit(context, ref, r, approve: true),
                      child: const Text('Review & approve'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
        ],
        TextField(
          decoration: const InputDecoration(
            hintText: 'Search doctors or specialties',
            prefixIcon: Icon(CupertinoIcons.search),
          ),
          onChanged: (v) => setState(() => search = v.toLowerCase().trim()),
        ),
        const SizedBox(height: 18),
        doctors.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => const EmptyState(
            title: 'Could not load doctors',
            message: 'Check your connection and try again.',
          ),
          data: (list) => Column(
            children: [
              if (list.isEmpty)
                const EmptyState(
                  title: 'Meet your first specialist',
                  message: 'Add a doctor profile or approve a joining doctor to begin.',
                ),
              for (final d in list.where(
                (d) => '${d.string('name')} ${d.string('specialty')}'
                    .toLowerCase()
                    .contains(search),
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Surface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const IconTile(CupertinoIcons.person),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    d.string('name'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    '${d.string('specialty')} · ${d.string('currency', 'PKR')} ${d.integer('fee')}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Tag(
                              d.data['active'] == true ? 'Active' : 'Inactive',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            OutlinedButton(
                              onPressed: () => edit(context, ref, d),
                              child: const Text('Edit profile'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  context.go('/staff/schedule?doctor=${d.id}'),
                              icon: const Icon(CupertinoIcons.clock, size: 16),
                              label: const Text('Schedule'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class HospitalManagementScreen extends ConsumerWidget {
  const HospitalManagementScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).asData!.value!;
    final details = ref.watch(hospitalDetailsProvider(session.hospitalId!));
    return WorkspacePage(
      title: 'Your hospital, thoughtfully presented.',
      subtitle: 'Keep the details patients rely on up to date.',
      children: [
        details.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, s) => const EmptyState(
            title: 'Could not load hospital',
            message: 'Check your connection.',
          ),
          data: (h) {
            if (h == null) {
              return const EmptyState(
                title: 'Hospital not found',
                message: 'Contact your platform administrator.',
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
                    editable: Environment.storageAvailable,
                  ),
                  const IconTile(CupertinoIcons.building_2_fill, size: 64),
                  const SizedBox(height: 20),
                  Text(
                    h.string('name'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(h.string('description')),
                  const SizedBox(height: 18),
                  Text(
                    '${h.string('area')}\n${h.string('phone')}\n${h.string('hours')}',
                    style: const TextStyle(height: 1.8),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in h.data['facilities'] as List? ?? [])
                        Tag('$f'),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () async {
                      final values = await editRecord(
                        context,
                        title: 'Update hospital information',
                        fields: [
                          FormFieldSpec(
                            'name',
                            'Hospital name',
                            initial: h.string('name'),
                          ),
                          FormFieldSpec(
                            'area',
                            'Location',
                            initial: h.string('area'),
                          ),
                          FormFieldSpec(
                            'description',
                            'Description',
                            initial: h.string('description'),
                            lines: 3,
                          ),
                          FormFieldSpec(
                            'phone',
                            'Contact phone',
                            initial: h.string('phone'),
                          ),
                          FormFieldSpec(
                            'hours',
                            'Operating hours',
                            initial: h.string('hours'),
                          ),
                          if (!Environment.firestorePatientBackend)
                            FormFieldSpec(
                              'facilities',
                              'Facilities (comma-separated)',
                              initial: (h.data['facilities'] as List? ?? [])
                                  .join(', '),
                            ),
                        ],
                      );
                      if (values != null && context.mounted) {
                        if (values['facilities'] is String) {
                          values['facilities'] =
                              (values['facilities'] as String)
                                  .split(',')
                                  .map((s) => s.trim())
                                  .where((s) => s.isNotEmpty)
                                  .toList();
                        }
                        await performAction(context, 'updateHospital', values);
                      }
                    },
                    child: const Text('Edit hospital details'),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
