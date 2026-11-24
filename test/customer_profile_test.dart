import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final photo = Uint8List.fromList([9, 8, 7]);

  test('Gender and photo are saved, listed and cleared', () {
    final store = CustomerStore(sqlite3.openInMemory(), 'owner');
    addTearDown(store.close);
    final customer = store.save(name: 'Ahmad', phone: '0700');
    expect(store.profile(customer.id), (gender: null, photo: null));

    store.saveProfile(customer.id, gender: Gender.male, photo: photo);
    expect(store.profile(customer.id).gender, Gender.male);
    expect(store.profile(customer.id).photo, photo);
    expect(store.customerPhotos([customer.id]), {customer.id: photo});

    store.saveProfile(customer.id, gender: Gender.female);
    expect(store.profile(customer.id).photo, isNull);
    expect(store.customerPhotos([customer.id]), isEmpty);

    store.saveProfile(customer.id);
    expect(store.profile(customer.id), (gender: null, photo: null));
    expect(
      () => store.saveProfile('missing', gender: Gender.male),
      throwsA(anything),
    );
  });

  test('Profiles are included in backups; older backups still restore', () {
    final source = CustomerStore(sqlite3.openInMemory(), 'owner');
    addTearDown(source.close);
    final customer = source.save(name: 'Maryam', phone: '');
    source.saveProfile(customer.id, gender: Gender.female, photo: photo);
    final backup = source.snapshot('midnight:dark:fa');
    expect((jsonDecode(utf8.decode(backup)) as Map)['version'], 4);

    final target = CustomerStore(sqlite3.openInMemory(), 'other');
    addTearDown(target.close);
    target.restoreSnapshot(backup);
    expect(target.profile(customer.id).gender, Gender.female);
    expect(target.profile(customer.id).photo, photo);

    // Version-2 backups (no profiles table) restore with empty profiles.
    final v2 = jsonDecode(utf8.decode(backup)) as Map<String, Object?>;
    v2['version'] = 2;
    (v2['tables']! as Map)
      ..remove('customer_profiles')
      ..remove('customer_numbers');
    target.restoreSnapshot(utf8.encode(jsonEncode(v2)));
    expect(target.search().single.id, customer.id);
    expect(target.profile(customer.id), (gender: null, photo: null));
  });
}
