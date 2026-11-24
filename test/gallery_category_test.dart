import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  test('Designs can be filtered by category and favorites', () {
    final store = CustomerStore(sqlite3.openInMemory(), 'owner');
    addTearDown(store.close);
    final coat = store.addDesign(
      'Coat',
      bytes,
      bytes,
      category: DesignCategory.men,
    );
    store.addDesign('Dress', bytes, bytes, category: DesignCategory.women);
    store.addDesign('Plain', bytes, bytes);

    expect(store.designs('', 0).length, 3);
    expect(
      store.designs('', 0, category: DesignCategory.men).single.name,
      'Coat',
    );
    expect(store.designs('', 0).last.category, DesignCategory.men);
    expect(store.designs('', 0, favoritesOnly: true), isEmpty);

    store.updateDesign(coat, favorite: true);
    expect(store.designs('', 0, favoritesOnly: true).single.id, coat);
    store.updateDesign(coat, category: DesignCategory.formal);
    final updated = store.designs('', 0, favoritesOnly: true).single;
    expect(updated.category, DesignCategory.formal);
    expect(updated.favorite, isTrue);
    expect(() => store.updateDesign(9999, favorite: true), throwsStateError);
  });

  test('Backups keep categories and favorites; old backups still restore', () {
    final source = CustomerStore(sqlite3.openInMemory(), 'owner');
    addTearDown(source.close);
    final id = source.addDesign(
      'Wedding',
      bytes,
      bytes,
      category: DesignCategory.formal,
    );
    source.updateDesign(id, favorite: true);
    final target = CustomerStore(sqlite3.openInMemory(), 'other');
    addTearDown(target.close);
    target.restoreSnapshot(source.snapshot('midnight:dark:fa'));
    final restored = target.designs('', 0).single;
    expect(restored.category, DesignCategory.formal);
    expect(restored.favorite, isTrue);

    // A version-1 backup (made before categories existed).
    final legacy = utf8.encode(
      jsonEncode({
        'version': 1,
        'appearance': 'emerald:dark',
        'tables': {
          'customers': [],
          'measurements': [],
          'tailoring_orders': [],
          'gallery_designs': [
            [7, 'Old design', base64Encode(bytes), base64Encode(bytes)],
          ],
        },
      }),
    );
    expect(target.restoreSnapshot(legacy), 'emerald:dark');
    final old = target.designs('', 0).single;
    expect(old.name, 'Old design');
    expect(old.category, DesignCategory.other);
    expect(old.favorite, isFalse);
  });

  test('Customer codes are short and searchable', () {
    final store = CustomerStore(sqlite3.openInMemory(), 'owner');
    addTearDown(store.close);
    final customer = store.save(name: 'Ahmad', phone: '0700');
    final code = customerCode(customer.number);
    expect(code, 'Q-01');
    final second = store.save(name: 'Second', phone: '');
    store.deleteCustomer(second);
    expect(store.save(name: 'Third', phone: '').number, 3);
    expect(store.search(query: code).single.id, customer.id);
    expect(store.orderCounts([customer.id]), isEmpty);
  });
}
