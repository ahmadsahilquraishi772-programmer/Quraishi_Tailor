import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'customer_store.dart';

Future<Database> openVerificationDatabase() async => sqlite3.openInMemory();

Future<CustomerStore> openCustomers(String owner) async {
  final directory = await getApplicationSupportDirectory();
  final database = sqlite3.open(path.join(directory.path, 'tailor.sqlite3'));
  try {
    final store = CustomerStore(database, owner);
    final owners = database.select(
      'SELECT owner FROM customers UNION SELECT owner FROM gallery_designs LIMIT 2',
    );
    if (owners.length == 1 && owners.single['owner'] != owner) {
      return CustomerStore(database, owners.single['owner'] as String);
    }
    if (owners.length > 1) {
      throw StateError(
        'Multiple legacy accounts found. Automatic merging is disabled.',
      );
    }
    return store;
  } catch (_) {
    database.close();
    rethrow;
  }
}
