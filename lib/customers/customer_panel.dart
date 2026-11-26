import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';

import '../orders/order_pdf.dart';

import '../data/customer_provider.dart';
import '../data/customer_store.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';
import '../design/appearance.dart';
import '../design/components.dart';
import '../design/strings.dart';
import '../orders/order_pdf_screen.dart';
import 'measurement_form.dart';
import 'order_panel.dart';

typedef _Filter = ({String query, int offset, Gender? gender});
typedef _Page = ({List<CustomerRecord> rows, Map<String, Uint8List> photos});

/// One page of customers with their photos and order counts, cached per
/// search so typing never re-reads photos that are already on screen.
final _results = FutureProvider.autoDispose.family<_Page, _Filter>((
  ref,
  filter,
) async {
  final store = await ref.watch(customerStoreProvider.future);
  final rows = store.search(
    query: filter.query,
    offset: filter.offset,
    gender: filter.gender,
  );
  final ids = rows.map((row) => row.id);
  return (rows: rows, photos: store.customerPhotos(ids));
});

/// Customer management, and the customer picker for measurements.
class CustomerPanel extends ConsumerStatefulWidget {
  const CustomerPanel({
    super.key,
    this.pickMeasurements = false,
    required this.title,
    required this.subtitle,
    this.onHome,
  });
  final bool pickMeasurements;
  final String title;
  final String subtitle;
  final VoidCallback? onHome;
  @override
  ConsumerState<CustomerPanel> createState() => _CustomerPanelState();
}

class _CustomerPanelState extends ConsumerState<CustomerPanel> {
  final search = TextEditingController();
  CustomerRecord? viewing;
  CustomerRecord? measuring;
  CustomerRecord? ordering;
  bool startNewOrder = false;
  Gender? genderFilter;
  int offset = 0;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> chooseFilter() async {
    final tr = Tr.of(context);
    final picked = await showModalBottomSheet<({Gender? value})>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(
                tr.filterTitle,
                textAlign: TextAlign.center,
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                children: [
                  for (final value in <Gender?>[null, ...Gender.values])
                    ChoiceChip(
                      label: Text(
                        value == null ? tr.all : tr.genderName(value),
                      ),
                      selected: genderFilter == value,
                      onSelected: (_) => Navigator.pop(sheet, (value: value)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        genderFilter = picked.value;
        offset = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final database = ref.watch(customerStoreProvider);
    if (database.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(tr),
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: tr.storageUnavailable,
            message: tr.storageUnavailableBody,
            action: FilledButton(
              onPressed: () => ref.invalidate(customerStoreProvider),
              child: Text(tr.retry),
            ),
          ),
        ],
      );
    }
    if (!database.hasValue) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [_header(tr), const LinearProgressIndicator()],
      );
    }
    final store = database.requireValue;
    if (ordering case final customer?) {
      return OrderPanel(
        store: store,
        customer: customer,
        startNew: startNewOrder,
        close: () => setState(() {
          ordering = null;
          startNewOrder = false;
        }),
      );
    }
    if (widget.pickMeasurements || measuring != null) {
      return MeasurementForm(
        key: ValueKey(measuring?.id),
        customer: measuring,
        store: store,
        onClose: (saved) {
          ref.invalidate(_results);
          if (widget.pickMeasurements) {
            widget.onHome?.call();
            return;
          }
          setState(() {
            // Return to the details page (refreshed) when we came from it.
            if (saved != null && viewing != null) viewing = saved;
            measuring = null;
          });
        },
      );
    }
    if (viewing case final customer?) {
      return _CustomerDetails(
        store: store,
        customer: customer,
        onBack: () => setState(() => viewing = null),
        onDelete: () {
          store.deleteCustomer(customer);
          ref.invalidate(_results);
          setState(() => viewing = null);
        },
        onEdit: () => setState(() => measuring = customer),
        onMeasure: () => setState(() => measuring = customer),
        onOrders: () => setState(() => ordering = customer),
        onNewOrder: () => setState(() {
          ordering = customer;
          startNewOrder = true;
        }),
      );
    }
    return _list(tr);
  }

  /// `[+]   مدیریت مشتریان   ←` as in the design.
  Widget _header(Tr tr) => BackHeader(
    title: widget.title,
    onBack: widget.onHome,
    action: const Icon(Icons.people_outline, color: Colors.white),
  );

  Widget _list(Tr tr) {
    final filter = (
      query: search.text.trim(),
      offset: offset,
      gender: genderFilter,
    );
    final results = ref.watch(_results(filter));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _header(tr),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() => offset = 0),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: tr.searchCustomers,
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            _FilterButton(
              active: genderFilter != null,
              tooltip: tr.filter,
              onTap: chooseFilter,
            ),
          ],
        ),
        results.when(
          skipLoadingOnReload: true,
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              StatusMessage(tr.searchFailed),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(_results(filter)),
                child: Text(tr.retry),
              ),
            ],
          ),
          data: (page) {
            final rows = page.rows;
            final unfiltered =
                filter.query.isEmpty && offset == 0 && genderFilter == null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                if (rows.isEmpty)
                  unfiltered
                      ? EmptyState(
                          icon: Icons.person_search_rounded,
                          title: tr.noCustomersTitle,
                          message: widget.pickMeasurements
                              ? tr.noCustomersPickBody
                              : tr.noCustomersBody,
                        )
                      : EmptyState(
                          icon: Icons.search_off_rounded,
                          title: tr.noMatchesTitle,
                          message: tr.noMatchesBody,
                        ),
                for (final record in rows)
                  _CustomerCard(
                    record: record,
                    photo: page.photos[record.id],

                    onTap: () => setState(() {
                      if (widget.pickMeasurements) {
                        measuring = record;
                      } else {
                        viewing = record;
                      }
                    }),
                  ),
                Pager(
                  offset: offset,
                  pageSize: CustomerStore.pageSize,
                  rowCount: rows.length,
                  onChanged: (value) => setState(() => offset = value),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// White square funnel button beside the search field.
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.active,
    required this.tooltip,
    required this.onTap,
  });
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? scheme.primary : scheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          child: SizedBox.square(
            dimension: 54,
            child: Icon(
              Icons.filter_alt_outlined,
              color: active ? Colors.white : scheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/// White card: photo · name · ID · phone   [n لباس] ›
class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.record,
    required this.photo,
    required this.onTap,
  });
  final CustomerRecord record;
  final Uint8List? photo;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      color: theme.colorScheme.surfaceContainerLowest,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            textDirection: TextDirection.ltr,
            spacing: 14,
            children: [
              CustomerAvatar(name: record.name, photo: photo, size: 66),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      record.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'ID: ${customerCode(record.number)}',
                      textDirection: TextDirection.ltr,
                      style: muted,
                    ),
                    if (record.phone.isNotEmpty)
                      Row(
                        spacing: 6,
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 16,
                            color: theme.colorScheme.onSurface,
                          ),
                          Flexible(
                            child: Text(
                              record.phone,
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // The design uses a right-pointing chevron in both languages.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Profile, quick actions and Overview / Measurements tabs for one customer.
class _CustomerDetails extends StatefulWidget {
  const _CustomerDetails({
    required this.store,
    required this.customer,
    required this.onBack,
    required this.onEdit,
    required this.onDelete,
    required this.onMeasure,
    required this.onOrders,
    required this.onNewOrder,
  });
  final CustomerStore store;
  final CustomerRecord customer;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMeasure;
  final VoidCallback onOrders;
  final VoidCallback onNewOrder;

  @override
  State<_CustomerDetails> createState() => _CustomerDetailsState();
}

class _CustomerDetailsState extends State<_CustomerDetails> {
  int tab = 0;
  late final CustomerProfile profile = _loadProfile();

  CustomerProfile _loadProfile() {
    try {
      return widget.store.profile(widget.customer.id);
    } on Exception {
      return (gender: null, photo: null);
    }
  }

  Future<void> share(Tr tr) async {
    final customer = widget.customer;
    try {
      final orders = <TailoringOrder>[];
      while (true) {
        final page = widget.store.orders(customer.id, offset: orders.length);
        orders.addAll(page);
        if (page.length < CustomerStore.pageSize) break;
      }
      final bytes = await buildOrderPdf(
        customer,
        null,
        PdfPageFormat.a4,
        current: widget.store.measurements(customer.id),
        photo: profile.photo,
        gender: profile.gender,
        history: orders,
        tr: tr,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: customerCode(customer.number) + '.pdf',
      );
    } catch (_) {
      if (mounted) showNotice(context, Tr.of(context).shareFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final theme = Theme.of(context);
    final customer = widget.customer;
    Map<Measurement, double> measurements;
    List<TailoringOrder> orders;
    try {
      measurements = widget.store.measurements(customer.id);
      orders = widget.store.orders(customer.id);
    } on Exception {
      measurements = const {};
      orders = const [];
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        BackHeader(title: tr.customerDetails, onBack: widget.onBack),
        Container(
          decoration: BoxDecoration(
            borderRadius: Design.radius,
            gradient: const LinearGradient(
              colors: [Color(0xff241237), Color(0xff60256c), Color(0xffa13265)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Design.inset),
            child: Column(
              spacing: 18,
              children: [
                Row(
                  textDirection: TextDirection.ltr,
                  spacing: 16,
                  children: [
                    CustomerAvatar(
                      name: customer.name,
                      photo: profile.photo,
                      size: 80,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            customer.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          if (profile.gender case final value?)
                            Text(
                              '${tr.gender}: ${tr.genderName(value)}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          SelectableText(
                            'ID: ${customerCode(customer.number)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          if (customer.phone.isNotEmpty)
                            Row(
                              spacing: 6,
                              children: [
                                const Icon(
                                  Icons.phone_outlined,
                                  size: 18,
                                  color: Colors.white,
                                ),
                                Flexible(
                                  child: SelectableText(
                                    customer.phone,
                                    style: const TextStyle(color: Colors.white),
                                    textDirection: TextDirection.ltr,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              selected: {tab},
              onSelectionChanged: (value) => setState(() => tab = value.first),
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(tr.isFa ? 'اطلاعات' : tr.overview),
                ),
                ButtonSegment(value: 1, label: Text(tr.measurementsTab)),
                ButtonSegment(value: 2, label: Text(tr.orders)),
              ],
            ),
          ),
        ),
        if (tab == 2)
          OrderPanel(
            store: widget.store,
            customer: customer,
            startNew: false,
            close: () => setState(() => tab = 0),
          )
        else if (tab == 1)
          _MeasurementSummary(values: measurements, onEdit: widget.onMeasure)
        else
          _Overview(
            orders: orders,
            onOrders: widget.onOrders,
            onNewOrder: widget.onNewOrder,
          ),
        Row(
          children: [
            _QuickAction(
              icon: Icons.picture_as_pdf,
              label: 'PDF',
              onTap: () {
                if (orders.isEmpty) {
                  showNotice(context, tr.noOrdersTitle);
                  return;
                }
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderPdfScreen(
                      customer: customer,
                      order: orders.first, gender: profile.gender,
                      photo: profile.photo,
                    ),
                  ),
                );
              },
            ),
            _QuickAction(
              icon: Icons.share_outlined,
              label: tr.share,
              onTap: () => share(tr),
            ),
            _QuickAction(
              icon: Icons.delete_outline,
              label: tr.delete,
              onTap: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialog) => AlertDialog(
                    title: Text(
                      tr.isFa
                          ? 'مشتری و سفارش‌هایش حذف شود؟'
                          : 'Delete customer and orders?',
                    ),
                    content: Text(customer.name),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialog, false),
                        child: Text(tr.cancel),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: Text(tr.delete),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && mounted) {
                  try {
                    widget.onDelete();
                  } catch (_) {
                    if (mounted) showNotice(context, tr.customerChanged);
                  }
                }
              },
            ),
            _QuickAction(
              icon: Icons.edit_outlined,
              label: tr.edit,
              onTap: widget.onEdit,
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = icon == Icons.delete_outline
        ? [const Color(0xffed224e), const Color(0xff880629)]
        : icon == Icons.picture_as_pdf
        ? [const Color(0xffff921e), const Color(0xffd9401a)]
        : [const Color(0xff9234b2), const Color(0xff381158)];
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: Design.radius,
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: Design.radius,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Icon(icon, color: Colors.white),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.orders,
    required this.onOrders,
    required this.onNewOrder,
  });
  final List<TailoringOrder> orders;
  final VoidCallback onOrders;
  final VoidCallback onNewOrder;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    if (orders.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_outlined,
        title: tr.noOrdersTitle,
        message: tr.noOrdersBody,
        action: FilledButton.icon(
          onPressed: onNewOrder,
          icon: const Icon(Icons.add_rounded),
          label: Text(tr.newOrder),
        ),
      );
    }
    final order = orders.first.details;
    return SectionPanel(
      title: tr.recentOrders,
      icon: Icons.receipt_long_outlined,
      trailing: TextButton(onPressed: onOrders, child: Text(tr.orders)),
      child: Column(
        spacing: 2,
        children: [
          if (order.garment != '—') _InfoRow(tr.garmentType, order.garment),
          _InfoRow(tr.quantity, tr.n(order.quantity)),
          if (order.unitPriceMinor case final price?)
            _InfoRow(tr.priceAfn, tr.amount(OrderTerms.amount(price))),
          if (order.visitDate case final day?)
            _InfoRow(tr.visitDate, tr.date(day)),
          if (order.deliveryDate case final day?)
            _InfoRow(tr.deliveryDate, tr.date(day)),
          if (order.notes.isNotEmpty) _InfoRow(tr.notes, order.notes),
        ],
      ),
    );
  }
}

class _MeasurementSummary extends StatelessWidget {
  const _MeasurementSummary({required this.values, required this.onEdit});
  final Map<Measurement, double> values;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return SectionPanel(
      title: tr.measurementsTitle(values.length),
      icon: Icons.straighten_outlined,
      trailing: IconButton(
        tooltip: tr.edit,
        onPressed: onEdit,
        icon: const Icon(Icons.edit_outlined),
      ),
      child: values.isEmpty
          ? Text(tr.noMeasurements)
          : Column(
              spacing: 2,
              children: [
                for (final field in Measurement.active)
                  if (values[field] case final cm?)
                    _InfoRow(
                      tr.measurement(field),
                      '${tr.length(cm)} ${tr.unitShort(tr.unit == LengthUnit.inch)}',
                    ),
              ],
            ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
