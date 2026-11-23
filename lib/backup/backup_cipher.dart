import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import '../data/customer_store.dart';

final _magic = ascii.encode('QTBACK01');
const overhead = 8 + 16 + 12 + 16;
typedef _Input = ({Uint8List bytes, String password, bool decrypt});

Future<Uint8List> protectBackup(Uint8List data, String password) =>
    compute(_transform, (bytes: data, password: password, decrypt: false));
Future<Uint8List> unlockBackup(Uint8List data, String password) =>
    compute(_transform, (bytes: data, password: password, decrypt: true));

Future<Uint8List> _transform(_Input input) async {
  final bytes = input.bytes;
  if (input.password.length < 10) {
    throw const FormatException('Use at least 10 characters.');
  }
  if (bytes.length >
      WorkshopSnapshot.maxBytes + (input.decrypt ? overhead : 0)) {
    throw const FormatException('Backup too large.');
  }
  if (input.decrypt &&
      (bytes.length < overhead ||
          !_magic.asMap().entries.every(
            (item) => bytes[item.key] == item.value,
          ))) {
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
    return Uint8List.fromList(
      await cipher.decrypt(box, secretKey: key, aad: _magic),
    );
  }
  final box = await cipher.encrypt(bytes, secretKey: key, aad: _magic);
  return (BytesBuilder()
        ..add(_magic)
        ..add(salt)
        ..add(box.concatenation()))
      .takeBytes();
}
