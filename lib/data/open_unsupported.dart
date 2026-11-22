import 'customer_store.dart';

Future<CustomerStore> openCustomers(String owner) async =>
    throw UnsupportedError(
      'Durable customer storage is not configured on this platform.',
    );
