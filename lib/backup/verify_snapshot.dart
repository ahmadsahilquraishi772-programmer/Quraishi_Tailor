import 'dart:typed_data';

import '../data/open_native.dart' if (dart.library.js_interop) '../data/open_web.dart';

import '../data/customer_store.dart';

typedef BackupCounts = ({int customers, int orders, int photos});

Future<BackupCounts> verifySnapshot(Uint8List snapshot) async {
  final db = await openVerificationDatabase();
  try {
    CustomerStore(db, 'verification').restoreSnapshot(snapshot);
    int count(String table) =>
        db.select('SELECT count(*) AS total FROM $table').single['total']
            as int;
    return (
      customers: count('customers'),
      orders: count('tailoring_orders'),
      photos: count('gallery_designs'),
    );
  } finally {
    db.close();
  }
}
