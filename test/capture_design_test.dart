import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/gallery/capture_design.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Camera cancellation, declined preview and account changes do not save photos', () async {
    final store = CustomerStore(sqlite3.openInMemory(), 'account');
    addTearDown(store.close);
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAALSURBVBhXY2BABwAAEgABp3qZbgAAAABJRU5ErkJggg==',
    );
    final file = XFile.fromData(bytes, name: 'test.png');
    bool current = true;
    expect(
      await captureDesign(
        store: store,
        isCurrent: () => current,
        pick: () async => null,
        confirm: (_) async => fail('Unexpected preview'),
      ),
      isFalse,
    );
    expect(
      await captureDesign(
        store: store,
        isCurrent: () => current,
        pick: () async => file,
        confirm: (_) async => false,
      ),
      isFalse,
    );
    expect(
      await captureDesign(
        store: store,
        isCurrent: () => current,
        pick: () async => file,
        confirm: (_) async {
          current = false;
          return true;
        },
      ),
      isFalse,
    );
    expect(store.designs('', 0), isEmpty);
    current = true;
    expect(
      await captureDesign(
        store: store,
        isCurrent: () => current,
        pick: () async => file,
        confirm: (thumb) async => thumb.isNotEmpty,
      ),
      isTrue,
    );
    expect(store.designImage(store.designs('', 0).single.id), bytes);
  });
}
