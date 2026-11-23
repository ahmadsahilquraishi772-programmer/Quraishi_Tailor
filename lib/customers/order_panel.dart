import 'package:material_ui/material_ui.dart';

import '../data/customer_store.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';
import '../orders/order_pdf_screen.dart';

class OrderPanel extends StatefulWidget {
  const OrderPanel({
    super.key,
    required this.store,
    required this.customer,
    required this.close,
  });
  final CustomerStore store;
  final CustomerRecord customer;
  final VoidCallback close;
  @override
  State<OrderPanel> createState() => _OrderPanelState();
}

class _OrderPanelState extends State<OrderPanel> {
  final garment = TextEditingController();
  final notes = TextEditingController();
  final quantity = TextEditingController();
  final price = TextEditingController();
  String? deliveryDate;
  String? visitDate;
  Collar? collar;
  Sleeve? sleeve;
  Hem? hem;
  final pockets = <Pocket>{};
  TailoringOrder? original;
  bool editing = false;
  int offset = 0;
  String error = '';

  @override
  void dispose() {
    garment.dispose();
    notes.dispose();
    quantity.dispose();
    price.dispose();
    super.dispose();
  }

  void edit([TailoringOrder? order]) {
    final details = order?.details;
    setState(() {
      original = order;
      garment.text = details?.garment ?? '';
      notes.text = details?.notes ?? '';
      quantity.text = (details?.quantity ?? 1).toString();
      price.text = details?.unitPriceMinor == null
          ? ''
          : OrderTerms.amount(details!.unitPriceMinor!);
      deliveryDate = details?.deliveryDate;
      visitDate = order == null
          ? OrderTerms.date(DateTime.now())
          : details?.visitDate;
      collar = details?.collar;
      sleeve = details?.sleeve;
      hem = details?.hem;
      pockets
        ..clear()
        ..addAll(details?.pockets ?? {});
      editing = true;
      error = '';
    });
  }

  void save() {
    try {
      widget.store.saveOrder(widget.customer.id, (
        garment: garment.text,
        quantity: OrderTerms.parseQuantity(quantity.text),
        unitPriceMinor: OrderTerms.parsePrice(price.text),
        deliveryDate: deliveryDate,
        visitDate: visitDate,
        notes: notes.text,
        collar: collar,
        sleeve: sleeve,
        hem: hem,
        pockets: pockets,
      ), original: original);
      setState(() {
        editing = false;
        offset = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order saved on this device.')),
      );
    } on FormatException catch (failure) {
      setState(() => error = failure.message);
    } on StateError {
      setState(
        () => error = 'Order changed. Cancel and reopen the current order.',
      );
    } on Exception {
      setState(
        () => error = 'Could not save the order. Your entries are still here.',
      );
    }
  }

  Widget dateField(String label, String? day, ValueChanged<String?> change) =>
      Column(
        children: [
          TextButton(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: day == null ? DateTime.now() : DateTime.parse(day),
                firstDate: DateTime(1),
                lastDate: DateTime(9999, 12, 31),
              );
              if (mounted && picked != null) {
                setState(() => change(OrderTerms.date(picked)));
              }
            },
            child: Text(
              day == null
                  ? 'Choose ${label.toLowerCase()} date'
                  : '$label: $day',
            ),
          ),
          if (day != null)
            TextButton(
              onPressed: () => setState(() => change(null)),
              child: Text('Clear ${label.toLowerCase()} date'),
            ),
        ],
      );

  Widget choices<T>(
    String label,
    List<T> options,
    String Function(T) name,
    T? current,
    void Function(T?) update,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Wrap(
        spacing: 8,
        children: [
          for (final item in options)
            ChoiceChip(
              label: Text(name(item)),
              selected: current == item,
              onSelected: (selected) =>
                  setState(() => update(selected ? item : null)),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (!editing) {
      List<TailoringOrder> rows;
      try {
        rows = widget.store.orders(widget.customer.id, offset: offset);
      } on Exception {
        return Column(
          children: [
            const Text('Could not load orders.'),
            TextButton(
              onPressed: widget.close,
              child: const Text('Back to customers'),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Orders · ${widget.customer.name}'),
          FilledButton(onPressed: () => edit(), child: const Text('New order')),
          if (rows.isEmpty) const Text('No orders on this page.'),
          for (final order in rows)
            ListTile(
              title: Text(order.details.garment),
              subtitle: Text(
                [
                  'Quantity: ${order.details.quantity}',
                  if (order.details.unitPriceMinor case final price?)
                    'Total: ${OrderTerms.amount(price * order.details.quantity)} AFN',
                  if (order.details.deliveryDate case final due?)
                    'Delivery: $due',
                  if (order.details.visitDate case final day?) 'Visit: $day',
                  if (order.details.notes.isNotEmpty) order.details.notes,
                ].join('\n'),
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => edit(order),
              trailing: IconButton(
                tooltip: 'Preview order PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        OrderPdfScreen(customer: widget.customer, order: order),
                  ),
                ),
              ),
            ),
          if (offset > 0)
            TextButton(
              onPressed: () => setState(() => offset -= CustomerStore.pageSize),
              child: const Text('Previous'),
            ),
          if (rows.length == CustomerStore.pageSize)
            TextButton(
              onPressed: () => setState(() => offset += CustomerStore.pageSize),
              child: const Text('Next'),
            ),
          TextButton(
            onPressed: widget.close,
            child: const Text('Back to customers'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.customer.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        TextField(
          controller: garment,
          decoration: const InputDecoration(labelText: 'Garment name'),
        ),
        if (original case final order?)
          ExpansionTile(
            title: const Text('Measurements at order creation'),
            children: [
              if (order.measurements == null)
                const Text(
                  'Historical measurements are unavailable for this order.',
                )
              else if (order.measurements!.isEmpty)
                const Text(
                  'No measurements were recorded when this order was created.',
                )
              else
                for (final field in Measurement.values)
                  if (order.measurements![field] case final value?)
                    ListTile(
                      title: Text(field.label),
                      trailing: Text('$value cm'),
                    ),
            ],
          )
        else
          const Text(
            'Saving this order also saves a copy of the current customer measurements.',
          ),
        TextField(
          controller: quantity,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Quantity'),
        ),
        TextField(
          controller: price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Unit price (AFN, optional)',
          ),
        ),
        dateField('Visit', visitDate, (day) => visitDate = day),
        dateField('Delivery', deliveryDate, (day) => deliveryDate = day),
        choices<Collar>(
          'یخن',
          Collar.values,
          (item) => item.label,
          collar,
          (value) => collar = value,
        ),
        choices<Sleeve>(
          'آستین',
          Sleeve.values,
          (item) => item.label,
          sleeve,
          (value) => sleeve = value,
        ),
        choices<Hem>(
          'دامن',
          Hem.values,
          (item) => item.label,
          hem,
          (value) => hem = value,
        ),
        const Text('جیب'),
        Wrap(
          spacing: 8,
          children: [
            for (final item in Pocket.values)
              FilterChip(
                label: Text(item.label),
                selected: pockets.contains(item),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    pockets.add(item);
                  } else {
                    pockets.remove(item);
                  }
                }),
              ),
          ],
        ),
        TextField(
          controller: notes,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'یادداشت'),
        ),
        if (error.isNotEmpty) Semantics(liveRegion: true, child: Text(error)),
        FilledButton(onPressed: save, child: const Text('Save order')),
        TextButton(
          onPressed: () => setState(() => editing = false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
