import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/gallery/share_design.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Share only the selected image with a generic name', () async {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    final store = CustomerStore(db, 'owner');
    final source = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAALSURBVBhXY2BABwAAEgABp3qZbgAAAABJRU5ErkJggg==',
    );
    store.addDesign('Sensitive customer name.jpg', source, source);
    final id = store.designs('', 0).single.id;
    final params = await prepareDesignShare(store, id);
    expect(params.fileNameOverrides, ['tailoring-design.png']);
    expect(params.text, isNull);
    expect(params.files!.single.mimeType, 'image/png');
    expect((await params.files!.single.readAsBytes()).take(8), source.take(8));
    await expectLater(
      prepareDesignShare(CustomerStore(db, 'other'), id),
      throwsStateError,
    );
  });
  test('Rename, sort and delete affect only the owning gallery', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    final store = CustomerStore(db, 'first');
    final other = CustomerStore(db, 'second');
    final bytes = Uint8List.fromList([1]);
    store.addDesign('alpha', bytes, bytes);
    store.addDesign('Beta', bytes, bytes);
    expect(store.designs('', 0).first.name, 'Beta');
    expect(store.designs('', 0, sort: DesignSort.name).first.name, 'alpha');
    final id = store.designs('beta', 0).single.id;
    expect(() => other.renameDesign(id, 'Other'), throwsStateError);
    expect(() => other.deleteDesign(id), throwsStateError);
    expect(() => store.renameDesign(id, '   '), throwsFormatException);
    store.renameDesign(id, ' Coat ');
    expect(store.designs('coat', 0).single.name, 'Coat');
    expect(store.designImage(id), bytes);
    store.deleteDesign(id);
    expect(store.designImage(id), isNull);
    expect(store.designs('', 0).single.name, 'alpha');
  });
  test('Rename, sort and delete affect only the owning gallery', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    final store = CustomerStore(db, 'first');
    final other = CustomerStore(db, 'second');
    final bytes = Uint8List.fromList([1]);
    store.addDesign('alpha', bytes, bytes);
    store.addDesign('Beta', bytes, bytes);
    expect(store.designs('', 0).first.name, 'Beta');
    expect(store.designs('', 0, sort: DesignSort.name).first.name, 'alpha');
    final id = store.designs('beta', 0).single.id;
    expect(() => other.renameDesign(id, 'Other'), throwsStateError);
    expect(() => other.deleteDesign(id), throwsStateError);
    expect(() => store.renameDesign(id, '   '), throwsFormatException);
    store.renameDesign(id, ' Coat ');
    expect(store.designs('coat', 0).single.name, 'Coat');
    expect(store.designImage(id), bytes);
    store.deleteDesign(id);
    expect(store.designImage(id), isNull);
    expect(store.designs('', 0).single.name, 'alpha');
  });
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
