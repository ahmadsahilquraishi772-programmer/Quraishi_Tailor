import 'package:sqlite3/wasm.dart';

import 'customer_store.dart';

final _engine = WasmSqlite3.loadFromUrlString('sqlite3.wasm');
final _workshop = _openWorkshop();

Future<WasmSqlite3> _openWorkshop() async {
  final engine = await _engine;
  final storage = await IndexedDbFileSystem.open(dbName: 'quraishi-tailor');
  engine.registerVirtualFileSystem(storage, makeDefault: true);
  return engine;
}

Future<CustomerStore> openCustomers(String owner) async {
  final database = (await _workshop).open('/tailor.sqlite3');
  try {
    return CustomerStore(database, owner);
  } catch (_) {
    database.close();
    rethrow;
  }
}

Future<CommonDatabase> openVerificationDatabase() async =>
    (await _engine).openInMemory();
