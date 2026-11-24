import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Brightness;
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/design/appearance.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('Customers can be filtered by gender', () {
    final store = CustomerStore(sqlite3.openInMemory(), 'owner');
    addTearDown(store.close);
    final ahmad = store.save(name: 'Ahmad', phone: '1');
    final maryam = store.save(name: 'Maryam', phone: '2');
    store.save(name: 'Unknown', phone: '3');
    store.saveProfile(ahmad.id, gender: Gender.male);
    store.saveProfile(maryam.id, gender: Gender.female);

    expect(store.search().length, 3);
    expect(store.search(gender: Gender.male).single.name, 'Ahmad');
    expect(store.search(gender: Gender.female).single.name, 'Maryam');
    expect(store.search(query: 'mar', gender: Gender.male), isEmpty);
  });

  test('The default look is the light Quraishi Royal theme', () {
    const appearance = Appearance();
    expect(appearance.palette, Palette.royal);
    expect(appearance.mode.name, 'light');
    final brand = appearance
        .theme(Brightness.light)
        .extension<BrandColors>()!;
    expect(brand.frame, Palette.royal.frameColors);
  });
}
