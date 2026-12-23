import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../../../core/widgets/ui.dart';
import '../../../core/services/environment.dart';
import '../../../core/services/spark_hospital_service.dart';
import '../../authentication/presentation/auth_controller.dart';

Future<bool> performAction(
  BuildContext context,
  String function,
  Map<String, dynamic> data, {
  String success = 'Changes saved.',
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final progress = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 20),
            Expanded(child: Text('Saving changes…')),
          ],
        ),
      ),
    ),
  );
  unawaited(navigator.push(progress));
  try {
    if (Environment.firestorePatientBackend) {
      await SparkHospitalService().call(function, data);
    } else {
      await FirebaseFunctions.instance.httpsCallable(function).call(data);
    }
    if (context.mounted) {
      showFeedback(context, success);
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      showFeedback(context, friendlyError(e));
    }
    return false;
  } finally {
    if (progress.isActive) navigator.removeRoute(progress);
  }
}

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.action,
  });
  final String title, subtitle;
  final List<Widget> children;
  final Widget? action;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageIntro(title, subtitle, trailing: action),
            ...children,
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );
}

class MetricCard extends StatelessWidget {
  const MetricCard(this.value, this.label, this.icon, {super.key});
  final String value, label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.all(20),
    child: Row(
      children: [
        IconTile(icon),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: Theme.of(context).textTheme.headlineMedium),
              Text(label, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );
}

class FormFieldSpec {
  const FormFieldSpec(
    this.key,
    this.label, {
    this.initial = '',
    this.number = false,
    this.lines = 1,
    this.required = true,
  });
  final String key, label, initial;
  final bool number, required;
  final int lines;
}

Future<Map<String, dynamic>?> editRecord(
  BuildContext context, {
  required String title,
  required List<FormFieldSpec> fields,
  Map<String, String>? choices,
  String? choiceLabel,
  String? choiceKey,
  String? selected,
  bool? active,
}) => showDialog<Map<String, dynamic>>(
  context: context,
  builder: (_) => _RecordEditor(
    title: title,
    fields: fields,
    choices: choices,
    choiceLabel: choiceLabel,
    choiceKey: choiceKey,
    selected: selected,
    active: active,
  ),
);

class _RecordEditor extends StatefulWidget {
  const _RecordEditor({
    required this.title,
    required this.fields,
    this.choices,
    this.choiceLabel,
    this.choiceKey,
    this.selected,
    this.active,
  });
  final String title;
  final List<FormFieldSpec> fields;
  final Map<String, String>? choices;
  final String? choiceLabel, choiceKey, selected;
  final bool? active;
  @override
  State<_RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends State<_RecordEditor> {
  final form = GlobalKey<FormState>();
  late Map<String, TextEditingController> inputs;
  String? selected;
  late bool active;
  @override
  void initState() {
    super.initState();
    inputs = {
      for (final f in widget.fields)
        f.key: TextEditingController(text: f.initial),
    };
    selected = widget.selected;
    active = widget.active ?? true;
  }

  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: TextFormField(
                    controller: inputs[f.key],
                    maxLines: f.lines,
                    keyboardType: f.number
                        ? TextInputType.number
                        : TextInputType.text,
                    decoration: InputDecoration(labelText: f.label),
                    validator: (v) {
                      if (f.required && (v?.trim().isEmpty ?? true)) {
                        return 'This field is required.';
                      }
                      if (f.number && int.tryParse(v ?? '') == null) {
                        return 'Enter a whole number.';
                      }
                      return null;
                    },
                  ),
                ),
              if (widget.choices != null)
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: widget.choiceLabel),
                  items: widget.choices!.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => selected = v,
                  validator: (v) => v == null ? 'Choose an option.' : null,
                ),
              if (widget.active != null)
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setState(() => active = v),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, <String, dynamic>{
              for (final f in widget.fields)
                f.key: f.number
                    ? int.parse(inputs[f.key]!.text.trim())
                    : inputs[f.key]!.text.trim(),
              if (widget.choiceKey != null) widget.choiceKey!: selected,
              if (widget.active != null) 'active': active,
            });
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
