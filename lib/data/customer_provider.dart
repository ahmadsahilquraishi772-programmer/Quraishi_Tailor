import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import 'customer_store.dart';
import 'open_unsupported.dart' if (dart.library.io) 'open_native.dart';

final customerStoreProvider = FutureProvider.autoDispose<CustomerStore>((
  ref,
) async {
  final account = ref.watch(sessionProvider).asData?.value;
  if (account == null || !account.verified) {
    throw StateError('A verified account is required');
  }
  final store = await openCustomers(account.uid);
  if (!ref.mounted) {
    store.close();
    throw StateError('Account session ended');
  }
  ref.onDispose(store.close);
  return store;
});
