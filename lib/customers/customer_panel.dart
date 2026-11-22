import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/customer_provider.dart';
import '../data/customer_store.dart';
import '../design/components.dart';
import 'measurement_form.dart';
import 'order_panel.dart';

typedef _Filter = ({String query, int offset});
final _results = FutureProvider.autoDispose
    .family<List<CustomerRecord>, _Filter>((ref, filter) async {
      final store = await ref.watch(customerStoreProvider.future);
      return store.search(query: filter.query, offset: filter.offset);
    });

class CustomerPanel extends ConsumerStatefulWidget {
  const CustomerPanel({super.key, this.pickMeasurements = false});
  final bool pickMeasurements;
  @override
  ConsumerState<CustomerPanel> createState() => _CustomerPanelState();
}

class _CustomerPanelState extends ConsumerState<CustomerPanel> {
  final search = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  CustomerRecord? original;
  CustomerRecord? measuring;
  CustomerRecord? ordering;
  bool editing = false;
  String error = '';
  int offset = 0;

  @override
  void dispose() {
    search.dispose();
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  void edit([CustomerRecord? record]) {
    name.text = record?.name ?? '';
    phone.text = record?.phone ?? '';
    setState(() {
      original = record;
      editing = true;
      error = '';
    });
  }

  void save() {
    try {
      ref
          .read(customerStoreProvider)
          .requireValue
          .save(name: name.text, phone: phone.text, original: original);
      ref.invalidate(_results);
      setState(() {
        editing = false;
        offset = 0;
        search.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer saved on this device.')),
      );
    } on FormatException {
      setState(
        () => error = 'Enter a name (up to 160 characters) and a phone number of at most 64 characters.',
      );
    } on StateError {
      ref.invalidate(_results);
      setState(
        () => error = 'Record unavailable or changed. Cancel and reopen the latest record.',
      );
    } on Exception {
      setState(
        () => error =
            'Could not save on this device. Your entries are still here.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = (query: search.text.trim(), offset: offset);
    final database = ref.watch(customerStoreProvider);
    if (database.hasError) {
      return Column(
        children: [
          const Text('Customer storage is unavailable on this device.'),
          TextButton(
            onPressed: () => ref.invalidate(customerStoreProvider),
            child: const Text('Retry'),
          ),
        ],
      );
    }
    if (!database.hasValue) return const LinearProgressIndicator();
    if (ordering case final customer?) {
      return OrderPanel(
        store: database.requireValue,
        customer: customer,
        close: () => setState(() => ordering = null),
      );
    }
    if (measuring case final customer?) {
      return MeasurementForm(
        customer: customer,
        store: database.requireValue,
        onClose: () {
          ref.invalidate(_results);
          setState(() => measuring = null);
        },
      );
    }
    if (editing) {
      return SectionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              original == null ? 'New customer' : 'Edit customer',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Customer name'),
            ),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)'),
            ),
            if (error.isNotEmpty)
              Semantics(liveRegion: true, child: Text(error)),
            FilledButton(onPressed: save, child: const Text('Save customer')),
            TextButton(
              onPressed: () => setState(() => editing = false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
    }
    final results = ref.watch(_results(filter));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.pickMeasurements)
          FilledButton(
            onPressed: () => edit(),
            child: const Text('Add customer'),
          ),
        TextField(
          controller: search,
          onChanged: (_) => setState(() => offset = 0),
          decoration: const InputDecoration(
            labelText: 'Search by name, phone or customer ID',
          ),
        ),
        results.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(_results(filter)),
            child: const Text('Search failed. Retry'),
          ),
          data: (rows) => Column(
            children: [
              if (rows.isEmpty)
                Text(
                  filter.query.isEmpty && offset == 0
                      ? 'No customers yet.'
                      : 'No matching customers on this page.',
                ),
              for (final record in rows)
                ListTile(
                  title: Text(record.name),
                  subtitle: widget.pickMeasurements
                      ? Text(record.phone)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(record.phone),
                            SelectableText('ID: ${record.id}'),
                            TextButton(
                              onPressed: () =>
                                  setState(() => ordering = record),
                              child: const Text('Orders'),
                            ),
                          ],
                        ),
                  trailing: widget.pickMeasurements
                      ? const Icon(Icons.chevron_right)
                      : IconButton(
                          tooltip: 'Customer measurements',
                          icon: const Icon(Icons.straighten_outlined),
                          onPressed: () => setState(() => measuring = record),
                        ),
                  onTap: () => widget.pickMeasurements
                      ? setState(() => measuring = record)
                      : edit(record),
                ),
              Wrap(
                children: [
                  if (offset > 0)
                    TextButton(
                      onPressed: () =>
                          setState(() => offset -= CustomerStore.pageSize),
                      child: const Text('Previous'),
                    ),
                  if (rows.length == CustomerStore.pageSize)
                    TextButton(
                      onPressed: () =>
                          setState(() => offset += CustomerStore.pageSize),
                      child: const Text('Next'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
