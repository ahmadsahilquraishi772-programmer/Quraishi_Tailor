import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../data/customer_store.dart';
import 'design_png.dart';

Future<XFile?> openDesignCamera() => ImagePicker().pickImage(
  source: ImageSource.camera,
  maxWidth: 2400,
  maxHeight: 2400,
  imageQuality: 85,
  requestFullMetadata: false,
);

Future<bool> captureDesign({
  required CustomerStore store,
  required bool Function() isCurrent,
  required Future<bool> Function(Uint8List thumbnail) confirm,
  Future<XFile?> Function() pick = openDesignCamera,
  DesignCategory category = DesignCategory.other,
}) async {
  final photo = await pick();
  if (photo == null || !isCurrent()) return false;
  if (await photo.length() > CustomerStore.maxImageBytes) {
    throw const FormatException();
  }
  final bytes = await photo.readAsBytes();
  final thumb = await designPng(bytes, maxEdge: thumbnailEdge);
  if (!isCurrent() || !await confirm(thumb) || !isCurrent()) return false;
  store.addDesign(
    'Design ${DateTime.now().toUtc().toIso8601String().split(".").first.replaceAll("T", " ")} UTC',
    bytes,
    thumb,
    category: category,
  );
  return true;
}
