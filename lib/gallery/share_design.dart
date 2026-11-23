import 'package:share_plus/share_plus.dart';

import '../data/customer_store.dart';
import 'design_png.dart';

Future<ShareParams> prepareDesignShare(CustomerStore store, int id) async {
  final original = store.designImage(id);
  if (original == null) throw StateError('Design unavailable');
  final image = await designPng(original, maxEdge: 1600);
  return ShareParams(
    files: [XFile.fromData(image, mimeType: 'image/png')],
    fileNameOverrides: const ['tailoring-design.png'],
  );
}
