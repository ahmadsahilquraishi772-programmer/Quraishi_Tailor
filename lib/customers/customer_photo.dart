import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../data/customer_store.dart';
import '../design/components.dart';
import '../design/strings.dart';
import '../gallery/capture_design.dart' show openDesignCamera;
import '../gallery/design_png.dart';

/// Lets the user take or choose a customer photo and returns a small PNG
/// (≤ 256 px), or null if they cancelled. Throws if the image is unusable.
Future<Uint8List?> pickCustomerPhoto(BuildContext context) async {
  final tr = Tr.of(context);
  var camera = false;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final choice = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(tr.takePhoto),
                onTap: () => Navigator.pop(sheet, true),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr.choosePhoto),
                onTap: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null) return null;
    camera = choice;
  }
  Uint8List? bytes;
  if (camera) {
    bytes = await (await openDesignCamera())?.readAsBytes();
  } else {
    const types = XTypeGroup(
      label: 'Photos',
      extensions: ['jpg', 'jpeg', 'png'],
      mimeTypes: ['image/jpeg', 'image/png'],
      uniformTypeIdentifiers: ['public.jpeg', 'public.png'],
    );
    final file = await openFile(acceptedTypeGroups: [types]);
    if (file == null) return null;
    if (await file.length() > CustomerStore.maxImageBytes) {
      throw const FormatException('Photo too large.');
    }
    bytes = await file.readAsBytes();
  }
  if (bytes == null) return null;
  return designPng(bytes, maxEdge: 256);
}

/// Two pill toggles: ✓ مرد (filled when chosen) and 👤 زن.
class GenderPicker extends StatelessWidget {
  const GenderPicker({super.key, required this.value, required this.onChanged});
  final Gender? value;
  final ValueChanged<Gender?> onChanged;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      spacing: 10,
      children: [
        for (final option in Gender.values)
          Expanded(
            child: Material(
              color: option == value
                  ? const Color(0xffb74b08)
                  : scheme.surfaceContainerLowest,
              shape: StadiumBorder(
                side: BorderSide(
                  color: option == value
                      ? scheme.primary
                      : scheme.outlineVariant,
                ),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                // Tapping the chosen option again clears it.
                onTap: () => onChanged(option == value ? null : option),
                child: SizedBox(
                  height: 46,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 10,
                    children: [
                      Icon(
                        option == value
                            ? Icons.check_circle_rounded
                            : Icons.person_outline_rounded,
                        color: option == value
                            ? Colors.white
                            : scheme.onSurfaceVariant,
                      ),
                      Text(
                        tr.genderName(option),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: option == value
                              ? Colors.white
                              : scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Customer photo (or initials) with a camera badge that changes it.
class PhotoBadge extends StatelessWidget {
  const PhotoBadge({
    super.key,
    required this.name,
    required this.photo,
    required this.size,
    required this.busy,
    required this.tooltip,
    required this.onTap,
  });
  final String name;
  final Uint8List? photo;
  final double size;
  final bool busy;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        CustomerAvatar(
          name: name,
          photo: photo,
          size: size,
        ),
        // Bottom corner towards the form fields, as in the design.
        PositionedDirectional(
          start: 0,
          bottom: 0,
          child: Tooltip(
            message: tooltip,
            child: Material(
              color: scheme.primary,
              shape: CircleBorder(
                side: BorderSide(color: scheme.surfaceContainerLowest, width: 3),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: busy ? null : onTap,
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.photo_camera_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

