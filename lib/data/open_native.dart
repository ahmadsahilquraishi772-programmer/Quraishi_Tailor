import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'customer_store.dart';

Future<CustomerStore> openCustomers(String owner) async {
  final directory = await getApplicationSupportDirectory();
  final database = sqlite3.open(path.join(directory.path, 'tailor.sqlite3'));
  try {
    return CustomerStore(database, owner);
  } catch (_) {
    database.close();
    rethrow;
  }
}
