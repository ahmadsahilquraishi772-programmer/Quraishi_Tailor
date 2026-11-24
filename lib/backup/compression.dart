/// Gzip compression that works on every platform the app ships to.
///
/// Native builds use `dart:io`; the web build uses the browser's built-in
/// `CompressionStream`. Both produce standard gzip, so a backup made on one
/// device restores on any other.
library;

export 'compression_unsupported.dart'
    if (dart.library.io) 'compression_io.dart'
    if (dart.library.js_interop) 'compression_web.dart';
