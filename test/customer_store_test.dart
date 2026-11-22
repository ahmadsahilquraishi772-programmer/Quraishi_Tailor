import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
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
    expect(store.pendingCount, 0);
  });
}
