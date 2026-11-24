import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/backup/backup_cipher.dart';
import 'package:quraishi_tailor/backup/compression.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/data/measurement.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('gzip round-trips bytes exactly', () async {
    final data = Uint8List.fromList(utf8.encode('Quraishi Tailor ' * 500));
    final packed = await compressBytes(data);
    expect(packed.length, lessThan(data.length ~/ 10));
    expect(await decompressBytes(packed), data);
  });

  test(
    'Backups are compressed, encrypted and restore to the original data',
    () async {
      final source = CustomerStore(sqlite3.openInMemory(), 'local-workshop');
      addTearDown(source.close);
      for (var i = 0; i < 40; i++) {
        final customer = source.save(name: 'Customer $i', phone: '070000$i');
        source.saveMeasurements(customer, {Measurement.waist: 80.0 + i});
      }
      final image = Uint8List.fromList(List.filled(4000, 7));
      source.addDesign('Design', image, image);
      expect(source.contents, (
        customers: 40,
        measurements: 40,
        orders: 0,
        photos: 1,
      ));

      final snapshot = source.snapshot('midnight:dark');
      expect(WorkshopSnapshot.createdAt(snapshot), isNotNull);
      const password = 'compressed backup test';
      final file = await protectBackup(snapshot, password);
      expect(ascii.decode(file.sublist(0, 8)), 'QTBACK02');
      expect(file.length, lessThan(snapshot.length));

      final restored = await unlockBackup(file, password);
      expect(restored, snapshot);
      final destination = CustomerStore(sqlite3.openInMemory(), 'other');
      addTearDown(destination.close);
      expect(destination.restoreSnapshot(restored), 'midnight:dark');
      expect(destination.contents, source.contents);
      expect(
        destination.designImage(destination.designs('', 0).single.id),
        image,
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
