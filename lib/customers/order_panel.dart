import 'package:material_ui/material_ui.dart';

import '../data/customer_store.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';
import '../design/appearance.dart';
import '../design/components.dart';
import '../design/date_picker.dart';
import '../design/strings.dart';
import '../orders/order_pdf_screen.dart';

class OrderPanel extends StatefulWidget {
  const OrderPanel({
    super.key,
    required this.store,
    required this.customer,
    required this.close,
    this.startNew = false,
  });
  final CustomerStore store;
  final CustomerRecord customer;
  final VoidCallback close;

  /// Open straight into a new order form.
  final bool startNew;
  @override
  State<OrderPanel> createState() => _OrderPanelState();
}

class _OrderPanelState extends State<OrderPanel> {
  final notes = TextEditingController();
  final quantity = TextEditingController();
  final price = TextEditingController();
  String? deliveryDate;
  String? visitDate;
  Collar? collar;
  Sleeve? sleeve;
  Hem? hem;
  bool sandStitch = false;
  final pockets = <Pocket>{};
  TailoringOrder? original;
  bool editing = false;
  int offset = 0;
  String error = '';

  @override
  void initState() {
    super.initState();
    if (widget.startNew) _load(null);
  }

  @override
  void dispose() {
    notes.dispose();
    quantity.dispose();
    price.dispose();
    super.dispose();
  }

  void _load(TailoringOrder? order) {
    final details = order?.details;
    original = order;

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
    sandStitch = details?.sandStitch ?? false;
    pockets
      ..clear()
      ..addAll(details?.pockets ?? {});
    editing = true;
    error = '';
  }

  void edit([TailoringOrder? order]) => setState(() => _load(order));

  void cancel() {
    if (widget.startNew && original == null) {
      widget.close();
    } else {
      setState(() => editing = false);
    }
  }

  void save(Tr tr) {
    try {
      widget.store.saveOrder(widget.customer.id, (
        garment: original?.details.garment ?? '—',
        quantity: OrderTerms.parseQuantity(quantity.text),
        unitPriceMinor: OrderTerms.parsePrice(price.text),
        deliveryDate: deliveryDate,
        visitDate: visitDate,
        notes: notes.text,
        collar: collar,
        sleeve: sleeve,
        hem: hem,
        sandStitch: sandStitch,
        pockets: pockets,
      ), original: original);
      setState(() {
        editing = false;
        offset = 0;
      });
      showNotice(context, tr.orderSaved);
    } on FormatException catch (failure) {
      setState(() => error = tr.orderInvalid(failure.message));
    } on StateError {
      setState(() => error = tr.orderChanged);
    } on Exception {
      setState(() => error = tr.orderSaveFailed);
    }
  }

  void openPdf(TailoringOrder order) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrderPdfScreen(
        customer: widget.customer,
        order: order,
        photo: widget.store.profile(widget.customer.id).photo, gender: widget.store.profile(widget.customer.id).gender,
      ),
    ),
  );

  Future<void> pickDate(String? day, ValueChanged<String?> change) async {
    final picked = await pickAppDate(
      context,
      day == null ? DateTime.now() : DateTime.parse(day),
    );
    if (mounted && picked != null) {
      setState(() => change(OrderTerms.date(picked)));
    }
  }

  Widget dateField(
    Tr tr,
    String label,
    String? day,
    ValueChanged<String?> change,
  ) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    borderRadius: Design.radius,
    child: ListTile(
      leading: const Icon(Icons.calendar_month_outlined),
      title: Text(label),
      subtitle: Text(tr.date(day)),
      onTap: () => pickDate(day, change),
      trailing: day == null
          ? const Icon(Icons.edit_calendar_outlined)
          : IconButton(
              tooltip: tr.clearDate(label),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() => change(null)),
            ),
    ),
  );

  /// One checkbox group for both single- and multi-select style options.
  Widget options<T>(
    String label,
    List<T> values,
    String Function(T) name,
    bool Function(T) isSelected,
    void Function(T item, bool selected) toggle,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleSmall),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in values)
            FilterChip(
              label: Text(name(item)),
              selected: isSelected(item),
              onSelected: (selected) => setState(() => toggle(item, selected)),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return editing ? _form(tr) : _list(tr);
  }

  Widget _list(Tr tr) {
    List<TailoringOrder> rows;
    try {
      rows = widget.store.orders(widget.customer.id, offset: offset);
    } on Exception {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          StatusMessage(tr.ordersLoadFailed),
          OutlinedButton(onPressed: widget.close, child: Text(tr.back)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        BackHeader(
          title: tr.orders,
          subtitle: widget.customer.name,
          onBack: widget.close,
          action: CircleAction(
            icon: Icons.add_rounded,
            tooltip: tr.newOrder,
            onPressed: () => edit(),
          ),
        ),
        if (rows.isEmpty)
          EmptyState(
            icon: Icons.receipt_long_outlined,
            title: tr.noOrdersTitle,
            message: tr.noOrdersBody,
          ),
        for (final order in rows)
          _OrderCard(
            order: order,
            onTap: () => edit(order),
            onPdf: () => openPdf(order),
          ),
        Pager(
          offset: offset,
          pageSize: CustomerStore.pageSize,
          rowCount: rows.length,
          onChanged: (value) => setState(() => offset = value),
        ),
      ],
    );
  }

  Widget _form(Tr tr) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      BackHeader(
        title: original == null ? tr.newOrder : tr.editOrder,
        subtitle: widget.customer.name,
        onBack: cancel,
      ),
      SectionPanel(
        title: tr.garmentSection,
        icon: Icons.checkroom_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr.quantity),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: tr.priceAfn,
                      helperText: tr.optional,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      SectionPanel(
        title: tr.datesSection,
        icon: Icons.event_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            dateField(tr, tr.visitDate, visitDate, (day) => visitDate = day),
            dateField(
              tr,
              tr.deliveryDate,
              deliveryDate,
              (day) => deliveryDate = day,
            ),
          ],
        ),
      ),
      SectionPanel(
        title: tr.styleSection,
        icon: Icons.design_services_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            TextField(
              controller: notes,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: tr.notes,
                alignLabelWithHint: true,
              ),
            ),
            CheckboxListTile(
              title: Text(tr.sandStitch),
              value: sandStitch,
              onChanged: (v) => setState(() => sandStitch = v ?? false),
            ),
            options<Collar>(
              tr.collar,
              Collar.values,
              (item) => tr.styleName(item.name, item.label),
              (item) => collar == item,
              (item, selected) => collar = selected ? item : null,
            ),
            options<Sleeve>(
              tr.sleeve,
              Sleeve.values,
              (item) => tr.styleName(item.name, item.label),
              (item) => sleeve == item,
              (item, selected) => sleeve = selected ? item : null,
            ),
            options<Pocket>(
              tr.pockets,
              Pocket.values,
              (item) => tr.styleName(item.name, item.label),
              pockets.contains,
              (item, selected) {
                if (selected) {
                  pockets.add(item);
                } else {
                  pockets.remove(item);
                }
              },
            ),
            options<Hem>(
              tr.hem,
              Hem.values,
              (item) => tr.styleName(item.name, item.label),
              (item) => hem == item,
              (item, selected) => hem = selected ? item : null,
            ),
          ],
        ),
      ),
      _snapshot(tr),
      if (error.isNotEmpty) StatusMessage(error),
      FormActions(
        saveLabel: tr.saveOrder,
        onSave: () => save(tr),
        onCancel: cancel,
      ),
    ],
  );

  Widget _snapshot(Tr tr) {
    final order = original;
    if (order == null) return StatusMessage(tr.snapshotNote, error: false);
    final saved = order.measurements;
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.history_rounded),
        title: Text(tr.measurementsAtOrder),
        shape: const Border(),
        children: [
          if (saved == null)
            ListTile(title: Text(tr.historyUnavailable))
          else if (saved.isEmpty)
            ListTile(title: Text(tr.noHistory))
          else
            for (final field in Measurement.active)
              if (saved[field] case final value?)
                ListTile(
                  dense: true,
                  title: Text(tr.measurement(field)),
                  trailing: Text(
                    '${tr.length(value)} ${tr.unitShort(tr.unit == LengthUnit.inch)}',
                  ),
                ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onTap,
    required this.onPdf,
  });
  final TailoringOrder order;
  final VoidCallback onTap;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    final details = order.details;
    final theme = Theme.of(context);
    final tr = Tr.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(
                spacing: 12,
                children: [
                  const IconBadge(Icons.checkroom_rounded),
                  Expanded(
                    child: Text(
                      details.garment == '—' ? tr.orders : details.garment,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: tr.previewPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: onPdf,
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoChip(Icons.layers_outlined, tr.qty(details.quantity)),
                  if (details.unitPriceMinor case final price?)
                    _InfoChip(
                      Icons.payments_outlined,
                      tr.amount(OrderTerms.amount(price * details.quantity)),
                    ),
                  if (details.deliveryDate case final due?)
                    _InfoChip(
                      Icons.local_shipping_outlined,
                      tr.deliveryOn(due),
                    ),
                  if (details.visitDate case final day?)
                    _InfoChip(Icons.event_outlined, tr.visitOn(day)),
                ],
              ),
              if (details.notes.isNotEmpty)
                Text(
                  details.notes,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Icon(icon, size: 16, color: scheme.primary),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
