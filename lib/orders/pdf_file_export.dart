import 'dart:typed_data';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

Future<bool> exportPdfFile(String filename, Uint8List bytes) async {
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
