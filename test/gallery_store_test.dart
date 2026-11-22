import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('Gallery survives reopen and isolates thumbnails and originals', () {
    final directory = Directory.systemTemp.createTempSync('gallery-test-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final path = '${directory.path}/test.sqlite';
    final first = CustomerStore(sqlite3.open(path), 'owner');
    final image = Uint8List.fromList([1, 2, 3]);
    final thumb = Uint8List.fromList([4, 5]);
    first.addDesign('Blue coat', image, thumb);
    first.close();
    final reopened = CustomerStore(sqlite3.open(path), 'owner');
    addTearDown(reopened.close);
    final design = reopened.designs('COAT', 0).single;
    expect(design.thumbnail, thumb);
    expect(reopened.designImage(design.id), image);
    expect(reopened.designs('other', 0), isEmpty);
    final other = CustomerStore(sqlite3.open(path), 'other');
    addTearDown(other.close);
    expect(other.designs('', 0), isEmpty);
    expect(other.designImage(design.id), isNull);
    expect(() => reopened.addDesign('', image, thumb), throwsFormatException);
  });
}
