import 'dart:io' show GZipCodec;
import 'dart:typed_data';

final _codec = GZipCodec(level: 9);

Future<Uint8List> compressBytes(Uint8List data) async =>
    Uint8List.fromList(_codec.encode(data));

Future<Uint8List> decompressBytes(Uint8List data) async =>
    Uint8List.fromList(_codec.decode(data));
