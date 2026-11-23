import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'customer_store.dart';
import 'open_unsupported.dart'
    if (dart.library.io) 'open_native.dart'
    if (dart.library.js_interop) 'open_web.dart';

final customerStoreProvider = FutureProvider.autoDispose<CustomerStore>((
  ref,
) async {
  final store = await openCustomers('local-workshop');
  if (!ref.mounted) {
    store.close();
    throw StateError('Workspace closed');
  }
  ref.onDispose(store.close);
  return store;
});
