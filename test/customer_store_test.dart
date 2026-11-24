import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('Existing customer lists migrate to indexed, stable pagination', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    final first = CustomerStore(db, 'account');
    for (var index = 0; index < 52; index++) {
      first.save(name: 'Same name', phone: index.toString());
    }
    db.execute('DROP TABLE customer_numbers');
    db.execute('DROP INDEX customers_by_name');
    db.userVersion = 7;
    final store = CustomerStore(db, 'account');
    final results = [...store.search(query: '  '), ...store.search(offset: 50)];
    expect(results.map((row) => row.id).toSet().length, 52);
    for (final row in results) {
      expect(row.number, int.parse(row.phone) + 1);
    }
    expect(store.nextCustomerNumber, 53);
    expect(store.pendingCount, 52);
    final plan = db.select(
      'EXPLAIN QUERY PLAN SELECT id,name,phone,revision FROM customers WHERE owner=? ORDER BY name COLLATE NOCASE,id LIMIT 50',
      ['account'],
    );
    expect(
      plan.map((row) => row['detail']).join(' '),
      contains('customers_by_name'),
    );
  });
  test(
    'Saved edits survive reopening, stale edits and cross-account writes fail',
    () {
      final folder = Directory.systemTemp.createTempSync('tailor-test');
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File.fromUri(folder.uri.resolve('test.sqlite3'));
      final first = CustomerStore(sqlite3.open(file.path), 'first');
      final record = first.save(name: '  Sample  ', phone: '123');
      first.save(name: 'Updated', phone: '456', original: record);
      expect(
        () => first.save(name: 'Stale', phone: '', original: record),
        throwsStateError,
      );
      first.close();
      final reopened = CustomerStore(sqlite3.open(file.path), 'first');
      addTearDown(reopened.close);
      expect(reopened.search(query: 'UPD').single.revision, 2);
      expect(reopened.search(query: '456').single.id, record.id);
      expect(reopened.pendingCount, 1);
      final other = CustomerStore(sqlite3.open(file.path), 'other');
      addTearDown(other.close);
      expect(other.search(), isEmpty);
      expect(other.pendingCount, 0);
      expect(
        () => other.save(name: 'Changed', phone: '', original: record),
        throwsStateError,
      );
    },
  );

  test('A queue failure rolls back the customer write', () {
    final db = sqlite3.openInMemory();
    final store = CustomerStore(db, 'account');
    addTearDown(store.close);
    db.execute(
      "CREATE TRIGGER reject_insert BEFORE INSERT ON pending_customers BEGIN SELECT RAISE(ABORT,'simulated failure'); END",
    );
    expect(
      () => store.save(name: 'Sample', phone: ''),
      throwsA(isA<SqliteException>()),
    );
    expect(store.search(), isEmpty);
    expect(store.nextCustomerNumber, 1);
    expect(store.pendingCount, 0);
  });
}
