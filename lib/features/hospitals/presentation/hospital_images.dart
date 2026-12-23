import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/ui.dart';
import '../../hospital_admin/presentation/workspace_widgets.dart';

class HospitalImages extends StatefulWidget {
  const HospitalImages({
    super.key,
    required this.hospitalId,
    required this.paths,
    this.editable = false,
  });
  final String hospitalId;
  final List<String> paths;
  final bool editable;
  @override
  State<HospitalImages> createState() => _HospitalImagesState();
}

class _HospitalImagesState extends State<HospitalImages> {
  bool busy = false;
  Future<void> upload() async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) {
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.length < 3 ||
          bytes.length >= 5 * 1024 * 1024 ||
          bytes[0] != 255 ||
          bytes[1] != 216 ||
          bytes[2] != 255) {
        throw StateError('Choose a JPEG image smaller than 5 MB.');
      }
      final path =
          'hospital_images/${widget.hospitalId}/${DateTime.now().microsecondsSinceEpoch}.jpg';
      await FirebaseStorage.instance
          .ref(path)
          .putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      if (mounted) {
        await performAction(context, 'setHospitalImages', {
          'paths': [...widget.paths, path],
        }, success: 'Hospital image added.');
      }
    } catch (e) {
      if (mounted) {
        showFeedback(
          context,
          e is StateError
              ? e.message.toString()
              : 'Could not upload the image. Check your connection.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (widget.paths.isNotEmpty) ...[
        SizedBox(
          height: 175,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.paths.length,
            separatorBuilder: (_, i) => const SizedBox(width: 12),
            itemBuilder: (context, i) => Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: FutureBuilder<String>(
                    future: FirebaseStorage.instance
                        .ref(widget.paths[i])
                        .getDownloadURL(),
                    builder: (context, s) => s.hasData
                        ? Image.network(
                            s.data!,
                            width: 260,
                            height: 175,
                            fit: BoxFit.cover,
                            errorBuilder: (_, e, s) => const SizedBox(
                              width: 260,
                              child: Center(child: Text('Image unavailable')),
                            ),
                          )
                        : const SizedBox(
                            width: 260,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                  ),
                ),
                if (widget.editable)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      onPressed: busy
                          ? null
                          : () async {
                              setState(() => busy = true);
                              await performAction(
                                context,
                                'setHospitalImages',
                                {
                                  'paths': [...widget.paths]..removeAt(i),
                                },
                                success: 'Image removed from hospital profile.',
                              );
                              if (mounted) {
                                setState(() => busy = false);
                              }
                            },
                      icon: const Icon(CupertinoIcons.xmark, size: 16),
                      tooltip: 'Remove image',
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
      if (widget.editable && widget.paths.length < 8)
        OutlinedButton.icon(
          onPressed: busy ? null : upload,
          icon: const Icon(CupertinoIcons.camera, size: 18),
          label: Text(busy ? 'Uploading…' : 'Add hospital image'),
        ),
      if (widget.editable) const SizedBox(height: 20),
    ],
  );
}
