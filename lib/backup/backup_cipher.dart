import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import '../data/customer_store.dart';
import 'compression.dart';

/// Backup file layout: magic (8) | salt (16) | nonce (12) | data | tag (16).
///
/// * `QTBACK02` — current: workshop snapshot gzip-compressed, then encrypted
///   with AES-256-GCM using a PBKDF2 key from the password.
/// * `QTBACK01` — older uncompressed backups; still restored as before.
final _compressedMagic = ascii.encode('QTBACK02');
final _legacyMagic = ascii.encode('QTBACK01');
const overhead = 8 + 16 + 12 + 16;
typedef _Input = ({Uint8List bytes, String password, bool decrypt});

Future<Uint8List> protectBackup(Uint8List data, String password) =>
    compute(_transform, (bytes: data, password: password, decrypt: false));
Future<Uint8List> unlockBackup(Uint8List data, String password) =>
    compute(_transform, (bytes: data, password: password, decrypt: true));

bool _startsWith(Uint8List bytes, List<int> magic) =>
    bytes.length >= magic.length &&
    Iterable<int>.generate(magic.length).every((i) => bytes[i] == magic[i]);

Future<Uint8List> _transform(_Input input) async {
  final bytes = input.bytes;
  if (input.password.length < 10) {
    throw const FormatException('Use at least 10 characters.');
  }
  if (bytes.length >
      WorkshopSnapshot.maxBytes + (input.decrypt ? overhead : 0)) {
    throw const FormatException('Backup too large.');
  }
  final compressed = _startsWith(bytes, _compressedMagic);
  if (input.decrypt &&
      (bytes.length < overhead ||
          !(compressed || _startsWith(bytes, _legacyMagic)))) {
    throw const FormatException('Unknown backup format.');
  }
  final random = Random.secure();
  final salt = input.decrypt
      ? bytes.sublist(8, 24)
      : List.generate(16, (_) => random.nextInt(256));
  final key = await Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKey(secretKey: SecretKey(utf8.encode(input.password)), nonce: salt);
  final cipher = AesGcm.with256bits();
  if (input.decrypt) {
    final box = SecretBox.fromConcatenation(
      bytes.sublist(24),
      nonceLength: 12,
      macLength: 16,
    );
    final plain = Uint8List.fromList(
      await cipher.decrypt(
        box,
        secretKey: key,
        aad: compressed ? _compressedMagic : _legacyMagic,
      ),
    );
    if (!compressed) return plain;
    final restored = await decompressBytes(plain);
    if (restored.length > WorkshopSnapshot.maxBytes) {
      throw const FormatException('Backup too large.');
    }
    return restored;
  }
  final packed = await compressBytes(bytes);
  final box = await cipher.encrypt(
    packed,
    secretKey: key,
    aad: _compressedMagic,
  );
  return (BytesBuilder()
        ..add(_compressedMagic)
        ..add(salt)
        ..add(box.concatenation()))
      .takeBytes();
}
