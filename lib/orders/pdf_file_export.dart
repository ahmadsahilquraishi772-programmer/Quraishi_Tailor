import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

Future<bool> exportPdfFile(String filename, Uint8List bytes) async {
  if (kIsWeb) {
    await XFile.fromData(bytes, name: filename, mimeType: 'application/pdf').saveTo(filename);
    return true;
  }
  if (defaultTargetPlatform == TargetPlatform.windows) {
    final destination = await getSaveLocation(
      suggestedName: filename,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf']),
      ],
    );
    if (destination == null) return false;
    await XFile.fromData(bytes).saveTo(destination.path);
    return true;
  }
  final destination = await FlutterFileDialog.saveFile(
    params: SaveFileDialogParams(
      fileName: filename,
      data: bytes,
      localOnly: true,
      mimeTypesFilter: const ['application/pdf'],
    ),
  );
  return destination != null && destination.isNotEmpty;
}
