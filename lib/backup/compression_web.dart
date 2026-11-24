import 'dart:js_interop';
import 'dart:typed_data';

@JS('CompressionStream')
extension type _CompressionStream._(JSObject _) implements JSObject {
  external _CompressionStream(String format);
}

@JS('DecompressionStream')
extension type _DecompressionStream._(JSObject _) implements JSObject {
  external _DecompressionStream(String format);
}

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external _Blob(JSArray<JSAny> parts);
  external _Stream stream();
}

extension type _Stream._(JSObject _) implements JSObject {
  external _Stream pipeThrough(JSObject transform);
}

@JS('Response')
extension type _Response._(JSObject _) implements JSObject {
  external _Response(_Stream body);
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

Future<Uint8List> _run(Uint8List data, JSObject transform) async {
  final stream = _Blob(<JSAny>[data.toJS].toJS).stream().pipeThrough(transform);
  final buffer = await _Response(stream).arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

Future<Uint8List> compressBytes(Uint8List data) =>
    _run(data, _CompressionStream('gzip'));

Future<Uint8List> decompressBytes(Uint8List data) =>
    _run(data, _DecompressionStream('gzip'));
