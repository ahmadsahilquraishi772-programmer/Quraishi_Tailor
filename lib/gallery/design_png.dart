import 'dart:typed_data';
import 'dart:ui' as ui;

/// Longest edge of gallery thumbnails: sharp in grid cards and always
/// within the store's 512 KB thumbnail limit.
const thumbnailEdge = 320;

Future<Uint8List> designPng(Uint8List bytes, {required int maxEdge}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 32000000) {
        throw const FormatException();
      }
      final codec = await descriptor.instantiateCodec(
        targetWidth:
            descriptor.width >= descriptor.height && descriptor.width > maxEdge
            ? maxEdge
            : null,
        targetHeight:
            descriptor.height > descriptor.width && descriptor.height > maxEdge
            ? maxEdge
            : null,
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          final data = await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (data == null) throw const FormatException();
          return data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
