import 'dart:typed_data';

import '../data/open_native.dart' if (dart.library.js_interop) '../data/open_web.dart';

import '../data/customer_store.dart';

typedef BackupCounts = ({
  int customers,
  int measurements,
  int orders,
  int photos,
  DateTime? createdAt,
});

/// Restores [snapshot] into a throw-away in-memory database to prove it is
/// complete and readable, and reports what it contains. Nothing on the
/// device changes.
Future<BackupCounts> verifySnapshot(Uint8List snapshot) async {
  final db = await openVerificationDatabase();
  try {
    final store = CustomerStore(db, 'verification')..restoreSnapshot(snapshot);
    final contents = store.contents;
    return (
      customers: contents.customers,
      measurements: contents.measurements,
      orders: contents.orders,
      photos: contents.photos,
      createdAt: WorkshopSnapshot.createdAt(snapshot),
    );
  } finally {
    db.close();
  }
}
