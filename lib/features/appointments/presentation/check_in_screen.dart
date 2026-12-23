import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/widgets/ui.dart';
import '../../hospital_admin/presentation/workspace_widgets.dart';

class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});
  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  final input = TextEditingController();
  bool scanning = false, busy = false;
  String? result;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> check(String value) async {
    if (busy) {
      return;
    }
    final raw = value.trim();
    final id = raw.startsWith('mediflow:v1:') ? raw.substring(12) : raw;
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(id)) {
      showFeedback(context, 'This is not a valid MediFlow appointment QR.');
      return;
    }
    setState(() {
      busy = true;
      scanning = false;
      result = null;
    });
    final ok = await performAction(context, 'checkIn', {
      'appointmentId': id,
    }, success: 'Patient checked in and queue token assigned.');
    if (mounted) {
      setState(() {
        busy = false;
        result = ok
            ? 'Checked in successfully. The patient’s queue updates automatically.'
            : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => WorkspacePage(
    title: 'A warm welcome, in one scan.',
    subtitle: 'QR check-in · Hospital staff only. The server validates the hospital, visit status, and check-in window.',
    children: [
      Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(CupertinoIcons.qrcode_viewfinder, size: 64),
            const SizedBox(height: 22),
            const SectionHeading('Check in a patient'),
            const Text(
              'Ask the patient to display the QR code from their confirmed appointment. Check-in is available from 60 minutes before until 30 minutes after the visit.',
            ),
            const SizedBox(height: 24),
            if (scanning) ...[
              SizedBox(
                height: 300,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MobileScanner(
                    onDetect: (capture) {
                      final value = capture.barcodes.firstOrNull?.rawValue;
                      if (value != null) {
                        check(value);
                      }
                    },
                    errorBuilder: (context, error) => Center(
                      child: Text(
                        'Camera unavailable: ${error.errorCode.name}. You can enter an appointment ID below.',
                      ),
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => scanning = false),
                child: const Text('Close camera'),
              ),
            ] else
              FilledButton.icon(
                onPressed: busy ? null : () => setState(() => scanning = true),
                icon: const Icon(CupertinoIcons.camera, size: 18),
                label: const Text('Scan appointment QR'),
              ),
            const SizedBox(height: 24),
            TextField(
              controller: input,
              decoration: const InputDecoration(
                labelText: 'Appointment ID or QR content',
                hintText: 'Enter the identifier from appointment details',
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: busy ? null : () => check(input.text),
              child: Text(
                busy ? 'Checking appointment…' : 'Validate & check in',
              ),
            ),
            if (result != null) ...[
              const SizedBox(height: 20),
              Tag(result!, icon: CupertinoIcons.checkmark_circle),
            ],
          ],
        ),
      ),
    ],
  );
}
