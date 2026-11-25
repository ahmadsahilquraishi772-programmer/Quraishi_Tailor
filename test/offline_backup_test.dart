import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/backup/backup_cipher.dart';
import 'package:quraishi_tailor/backup/verify_snapshot.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/data/measurement.dart';
import 'package:quraishi_tailor/data/tailoring_order.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('A copied .qtbackup verifies independently and restores after reopening the destination', () async {
    final root = Directory.systemTemp.createTempSync('tailor-transfer-');
    addTearDown(() => root.deleteSync(recursive: true));
    final laptop = Directory.fromUri(root.uri.resolve('laptop/'))..createSync();
    final phone = Directory.fromUri(root.uri.resolve('phone/'))..createSync();
    final source = CustomerStore(
      sqlite3.open(laptop.uri.resolve('workshop.db').toFilePath()),
      'local-workshop',
    );
    final customer = source.save(name: 'Sample customer', phone: '12345');
    final image = Uint8List.fromList([23, 45]);
    source.addDesign('Design', image, image);
    final snapshot = source.snapshot('emerald:dark');
    source.close();
    const password = 'offline transfer test';
    final original = File.fromUri(laptop.uri.resolve('test.qtbackup'));
    await original.writeAsBytes(
      await protectBackup(snapshot, password),
      flush: true,
    );
    final copy = await original.copy(
      phone.uri.resolve('test.qtbackup').toFilePath(),
    );
    final plain = await unlockBackup(await copy.readAsBytes(), password);
    final path = phone.uri.resolve('workshop.db').toFilePath();
    final destination = CustomerStore(sqlite3.open(path), 'local-workshop');
    destination.save(name: 'Destination only', phone: '');
    final info = await verifySnapshot(plain);
    expect(
      (info.customers, info.measurements, info.orders, info.photos),
      (1, 0, 0, 1),
    );
    expect(info.createdAt, isNotNull);
    expect(destination.search().single.name, 'Destination only');
    expect(destination.restoreSnapshot(plain), 'emerald:dark');
    destination.close();
    final reopened = CustomerStore(sqlite3.open(path), 'local-workshop');
    addTearDown(reopened.close);
    expect(reopened.search().single.id, customer.id);
    expect(reopened.designImage(reopened.designs('', 0).single.id), image);
    final damaged = await copy.readAsBytes();
    damaged[damaged.length - 1] ^= 1;
    await expectLater(unlockBackup(damaged, password), throwsA(anything));
  }, timeout: const Timeout(Duration(minutes: 5)));
  test('Transfer complete workshop between independent databases; invalid restore rolls back', () {
    final old = CustomerStore(sqlite3.openInMemory(), 'previous-uid');
    final fresh = CustomerStore(sqlite3.openInMemory(), 'local-workshop');
    addTearDown(old.close);
    addTearDown(fresh.close);
    final customer = old.save(name: 'Sample', phone: '123');
    old.saveMeasurements(customer, {Measurement.waist: 82.5});
    old.saveOrder(customer.id, (
      garment: 'Coat',
      quantity: 2,
      unitPriceMinor: 2000,
      visitDate: null,
      deliveryDate: null,
      notes: 'یادداشت',
      collar: Collar.indian,
      sleeve: null,
      hem: null,
      sandStitch: false,
      pockets: {Pocket.side},
    ));
    final image = Uint8List.fromList([12, 42]);
    old.addDesign('Design', image, image);
    fresh.save(name: 'Previous destination', phone: '');
    final backup = old.snapshot('emerald:dark');
    expect(fresh.restoreSnapshot(backup), 'emerald:dark');
    expect(fresh.search().single.id, customer.id);
    expect(fresh.measurements(customer.id), old.measurements(customer.id));
    expect(
      fresh.orders(customer.id).single.measurements,
      old.measurements(customer.id),
    );
    expect(fresh.orders(customer.id).single.details.notes, 'یادداشت');
    expect(fresh.designImage(fresh.designs('', 0).single.id), image);
    final broken = jsonDecode(utf8.decode(backup)) as Map;
    broken['tables']['gallery_designs'] = [[]];
    expect(
      () => fresh.restoreSnapshot(utf8.encode(jsonEncode(broken))),
      throwsFormatException,
    );
    // A restored workshop backs up to the same data (only the timestamp
    // differs).
    Map<String, Object?> content(List<int> bytes) {
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      return {'appearance': data['appearance'], 'tables': data['tables']};
    }

    expect(content(fresh.snapshot('emerald:dark')), content(backup));
  });
  test('Portable encrypted envelope rejects a wrong password', () async {
    final plain = utf8.encode('sensitive records');
    final encrypted = await protectBackup(plain, 'local backup passphrase');
    expect(await unlockBackup(encrypted, 'local backup passphrase'), plain);
    await expectLater(
      unlockBackup(encrypted, 'incorrect passphrase'),
      throwsA(anything),
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
