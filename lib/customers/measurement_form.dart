import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/customer_store.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';
import '../design/components.dart';
import '../design/date_picker.dart';
import '../design/strings.dart';
import 'customer_photo.dart';

class MeasurementForm extends StatefulWidget {
  const MeasurementForm({
    super.key,
    required this.customer,
    required this.store,
    required this.onClose,
  });
  final CustomerRecord? customer;
  final CustomerStore store;

  /// Called with the saved customer, or null when cancelled.
  final ValueChanged<CustomerRecord?> onClose;
  @override
  State<MeasurementForm> createState() => _MeasurementFormState();
}

class _MeasurementFormState extends State<MeasurementForm> {
  late final name = TextEditingController(text: widget.customer?.name);
  late final phone = TextEditingController(text: widget.customer?.phone);
  final price = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final inputs = {
    for (final field in Measurement.values) field: TextEditingController(),
  };
  final canonical = <Measurement, double>{};

  final edited = <Measurement>{};
  var unit = LengthUnit.cm;
  Gender? gender;
  Uint8List? photo;
  final notes = TextEditingController();
  bool second = false;
  Collar? collar;
  Sleeve? sleeve;
  Hem? hem;
  Set<Pocket> pockets = {};
  TailoringOrder? originalOrder;
  String? garment;
  String? visitDate = OrderTerms.date(DateTime.now());
  String? deliveryDate;
  String error = '';
  bool loaded = false;
  bool loadFailed = false;
  bool photoBusy = false;

  @override
  void initState() {
    super.initState();
    final customer = widget.customer;
    if (customer == null) {
      loaded = true;
      return;
    }
    try {
      canonical.addAll(widget.store.measurements(customer.id));
      originalOrder = widget.store.orders(customer.id).firstOrNull;
      final details = originalOrder?.details;
      if (details != null) {
        garment = details.garment;
        quantity.text = details.quantity.toString();
        if (details.unitPriceMinor case final amount?)
          price.text = OrderTerms.amount(amount);
        visitDate = details.visitDate;
        deliveryDate = details.deliveryDate;
        notes.text = details.notes;
        collar = details.collar;
        sleeve = details.sleeve;
        hem = details.hem;
        pockets = {...details.pockets};
      }
      final profile = widget.store.profile(customer.id);
      gender = profile.gender;
      photo = profile.photo;
      display();
      loaded = true;
    } on Exception {
      loadFailed = true;
    }
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    notes.dispose();
    price.dispose();
    quantity.dispose();
    for (final input in inputs.values) {
      input.dispose();
    }
    super.dispose();
  }

  void display() {
    for (final entry in inputs.entries) {
      final cm = canonical[entry.key];
      entry.value.text = cm == null
          ? ''
          : (cm / unit.centimeters)
                .toStringAsFixed(4)
                .replaceFirst(RegExp(r'\.?0+$'), '');
    }
  }

  bool collect(Tr tr) {
    final next = {...canonical};
    for (final field in edited) {
      final text = inputs[field]!.text.trim();
      try {
        if (text.isEmpty) {
          next.remove(field);
        } else {
          next[field] = unit.parse(text);
        }
      } on FormatException {
        setState(() => error = tr.invalidMeasurement(field.label));
        return false;
      }
    }
    canonical
      ..clear()
      ..addAll(next);
    edited.clear();
    error = '';
    return true;
  }

  void toggleUnit(Tr tr) {
    if (!collect(tr)) return;
    setState(() {
      unit = unit == LengthUnit.cm ? LengthUnit.inch : LengthUnit.cm;
      display();
    });
  }

  Future<void> pickPhoto() async {
    if (photoBusy) return;
    setState(() => photoBusy = true);
    try {
      final picked = await pickCustomerPhoto(context);
      if (picked != null && mounted) setState(() => photo = picked);
    } catch (_) {
      if (mounted) showNotice(context, Tr.of(context).photoFailed);
    } finally {
      if (mounted) setState(() => photoBusy = false);
    }
  }

  Future<void> pickGarment(Tr tr) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: [
            for (final option in tr.garmentPresets)
              ListTile(
                title: Text(option),
                trailing: option == garment
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(sheet).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.pop(sheet, option),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => garment = picked);
  }

  Future<void> pickDate(String? day, ValueChanged<String?> change) async {
    final picked = await pickAppDate(
      context,
      day == null ? DateTime.now() : DateTime.parse(day),
    );
    if (mounted && picked != null) {
      setState(() => change(OrderTerms.date(picked)));
    }
  }

  void save(Tr tr) {
    if (!collect(tr)) return;

    late final OrderDetails order;
    try {
      order = (
        garment: garment ?? tr.garmentPresets.first,
        quantity: OrderTerms.parseQuantity(quantity.text),
        unitPriceMinor: OrderTerms.parsePrice(price.text),
        deliveryDate: deliveryDate,
        visitDate: visitDate,
        notes: notes.text.trim(),
        collar: collar,
        sleeve: sleeve,
        hem: hem,
        pockets: pockets,
      );
      OrderTerms.validate(order);
    } on FormatException catch (failure) {
      setState(() => error = tr.orderInvalid(failure.message));
      return;
    }
    if (!second) {
      if (name.text.trim().isEmpty ||
          name.text.trim().length > 160 ||
          phone.text.trim().length > 64) {
        setState(() => error = tr.customerInvalid);
        return;
      }
      setState(() => second = true);
      _scrollTop();
      return;
    }
    try {
      final record = widget.store.saveRegistration(
        name: name.text,
        phone: phone.text,
        original: widget.customer,
        values: canonical,
        photo: photo,
        gender: gender,
        order: order,
        originalOrder: originalOrder,
      );
      showNotice(context, tr.savedAll);
      widget.onClose(record);
    } on FormatException {
      setState(() => error = tr.customerInvalid);
    } on StateError {
      setState(() => error = tr.customerChanged);
    } on Exception {
      setState(() => error = tr.measurementsSaveFailed);
    }
  }

  Widget options<T>(
    String title,
    List<T> values,
    String Function(T) label,
    bool Function(T) selected,
    void Function(T) change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(),
      Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      for (final value in values)
        InkWell(
          onTap: () => setState(() => change(value)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(
                  selected(value)
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  size: 16,
                  color: selected(value) ? Colors.orange : Colors.white70,
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    label(value),
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
  void adjustCount(int delta) {
    int count;
    try {
      count = OrderTerms.parseQuantity(quantity.text);
    } on FormatException {
      count = 1;
    }
    quantity.text = (count + delta).clamp(1, OrderTerms.maxQuantity).toString();
  }

  void _scrollTop() {
    final position = Scrollable.maybeOf(context)?.position;
    if (position != null) position.jumpTo(position.minScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final scheme = Theme.of(context).colorScheme;
    final inch = unit == LengthUnit.inch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        BackHeader(
          title: second
              ? (tr.isFa ? 'ثبت اندازه‌های بدن' : 'Body measurements')
              : widget.customer == null
              ? tr.newCustomer
              : (tr.isFa ? 'ثبت اندازه لباس' : 'Register Measurements'),
          onBack: () {
            if (second) {
              setState(() {
                second = false;
                error = '';
              });
              _scrollTop();
            } else {
              widget.onClose(null);
            }
          },
        ),
        if (loadFailed) StatusMessage(tr.measurementsLoadFailed),
        if (loaded && !second) ...[
          Card(
            color: const Color(0xff301330),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 14,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 10,
                          children: [
                            _Labeled(
                              label: tr.customerName,
                              required: true,
                              child: _Input(
                                key: const Key('customer-name'),
                                controller: name,
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Semantics(
                                label: tr.customerId,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: const Color(0xff462740),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    child: Text(
                                      'ID   ${customerCode(widget.customer?.number ?? widget.store.nextCustomerNumber)}',
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(
                                        color: Color(0xffffdb9c),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            _Labeled(
                              label: tr.phone,
                              child: _Input(
                                key: const Key('customer-phone'),
                                controller: phone,
                                keyboard: TextInputType.phone,
                                ltr: true,
                                icon: Icons.phone_outlined,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 22),
                        child: PhotoBadge(
                          name: name.text,
                          photo: photo,
                          size: 78,
                          busy: photoBusy,
                          tooltip: photo == null ? tr.addPhoto : tr.changePhoto,
                          onTap: pickPhoto,
                        ),
                      ),
                    ],
                  ),
                  _Labeled(
                    label: tr.gender,
                    child: GenderPicker(
                      value: gender,
                      onChanged: (value) => setState(() => gender = value),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 8,
                    children: [
                      Expanded(
                        flex: 4,
                        child: _Labeled(
                          label: tr.garmentType,
                          child: _Box(
                            onTap: () => pickGarment(tr),
                            trailing: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                            ),
                            child: Text(
                              garment ?? tr.garmentPresets.first,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: garment == null
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: _Labeled(
                          label: tr.priceAfn,
                          child: _Input(
                            controller: price,
                            center: true,
                            keyboard: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: _Labeled(
                          label: tr.visitDate,
                          child: _DateBox(
                            text: visitDate == null
                                ? tr.notSet
                                : tr.date(visitDate),
                            onTap: () =>
                                pickDate(visitDate, (d) => visitDate = d),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _Labeled(
                          label: tr.quantity,
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => adjustCount(1),
                                visualDensity: VisualDensity.compact,
                                color: Colors.white,
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                              Expanded(
                                child: _Input(
                                  controller: quantity,
                                  center: true,
                                  keyboard: TextInputType.number,
                                ),
                              ),
                              IconButton(
                                onPressed: () => adjustCount(-1),
                                visualDensity: VisualDensity.compact,
                                color: Colors.white,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _Labeled(
                          label: tr.deliveryDate,
                          child: _DateBox(
                            text: deliveryDate == null
                                ? tr.notSet
                                : tr.date(deliveryDate),
                            onTap: () =>
                                pickDate(deliveryDate, (d) => deliveryDate = d),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _Labeled(
                    label: tr.notes,
                    child: TextField(
                      controller: notes,
                      minLines: 2,
                      maxLines: 3,
                      maxLength: 4000,
                      decoration: _compact(scheme).copyWith(counterText: ''),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (loaded && second)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Card(
                  color: const Color(0xff411e49),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr.isFa ? 'اندازه' : 'Size',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                              ),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => toggleUnit(tr),
                              icon: const Icon(
                                Icons.swap_horiz_rounded,
                                size: 18,
                              ),
                              label: Text(inch ? 'in' : 'cm'),
                            ),
                          ],
                        ),
                        for (final (index, field)
                            in Measurement.values
                                .where(
                                  (field) =>
                                      field != Measurement.trouserLength ||
                                      canonical.containsKey(field),
                                )
                                .indexed) ...[
                          if (index > 0)
                            Divider(
                              height: 1,
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.4,
                              ),
                            ),
                          _MeasurementRow(
                            number: tr.n(index + 1),
                            label: field.label,
                            unit: inch ? 'in' : 'cm',
                            controller: inputs[field]!,
                            onChanged: () => edited.add(field),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Card(
                  color: const Color(0xff34243d),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr.isFa ? 'انتخاب مدل لباس' : 'Garment style',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        options(
                          tr.collar,
                          Collar.values,
                          (v) => v.label,
                          (v) => v == collar,
                          (v) => collar = v == collar ? null : v,
                        ),
                        options(
                          tr.sleeve,
                          Sleeve.values,
                          (v) => v.label,
                          (v) => v == sleeve,
                          (v) => sleeve = v == sleeve ? null : v,
                        ),
                        options(
                          tr.pockets,
                          Pocket.values,
                          (v) => v.label,
                          pockets.contains,
                          (v) {
                            if (!pockets.remove(v)) pockets.add(v);
                          },
                        ),
                        options(
                          tr.hem,
                          Hem.values,
                          (v) => v.label,
                          (v) => v == hem,
                          (v) => hem = v == hem ? null : v,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (error.isNotEmpty) StatusMessage(error),
        GradientButton(
          label: second
              ? tr.saveMeasurements
              : (tr.isFa ? 'ذخیره و ادامه' : 'Save and continue'),
          icon: Icons.save_outlined,
          onPressed: loaded ? () => save(tr) : null,
        ),
      ],
    );
  }
}

/// Bold label above a field, with a red star when required.
class _Labeled extends StatelessWidget {
  const _Labeled({
    required this.label,
    required this.child,
    this.required = false,
  });
  final String label;
  final Widget child;
  final bool required;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 5,
    children: [
      Text.rich(
        TextSpan(
          text: label,
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Color(0xffe53935)),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: Colors.white,
          fontSize: 12.5,
        ),
      ),
      child,
    ],
  );
}

const _fieldRadius = BorderRadius.all(Radius.circular(14));

InputDecoration _compact(ColorScheme scheme, {IconData? icon}) =>
    InputDecoration(
      isDense: true,
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      suffixIcon: icon == null ? null : Icon(icon, size: 20),
      border: const OutlineInputBorder(borderRadius: _fieldRadius),
      enabledBorder: OutlineInputBorder(
        borderRadius: _fieldRadius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: _fieldRadius,
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    );

class _Input extends StatelessWidget {
  const _Input({
    super.key,
    required this.controller,
    this.keyboard,
    this.icon,
    this.center = false,
    this.ltr = false,
  });
  final TextEditingController controller;
  final TextInputType? keyboard;
  final IconData? icon;
  final bool center;
  final bool ltr;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: keyboard,
    textAlign: center ? TextAlign.center : TextAlign.start,
    textDirection: ltr ? TextDirection.ltr : null,
    textInputAction: TextInputAction.next,
    style: const TextStyle(fontWeight: FontWeight.w700),
    decoration: _compact(Theme.of(context).colorScheme, icon: icon),
  );
}

/// White rounded box that looks like a field (read-only or tappable).
class _Box extends StatelessWidget {
  const _Box({required this.child, this.onTap, this.trailing});
  final Widget child;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: _fieldRadius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const RoundedRectangleBorder(borderRadius: _fieldRadius),
        child: SizedBox(
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Expanded(child: Center(child: child)),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Box(
    onTap: onTap,
    trailing: Icon(
      Icons.calendar_month_outlined,
      color: Theme.of(context).colorScheme.onSurface,
    ),
    child: Text(
      text,
      maxLines: 1,
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
  );
}

/// `1   قد کرتی   [ 102 ]   [سانتی‌متر]`
class _MeasurementRow extends StatelessWidget {
  const _MeasurementRow({
    required this.number,
    required this.label,
    required this.unit,
    required this.controller,
    required this.onChanged,
  });
  final String number;
  final String label;
  final String unit;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          spacing: 3,
          children: [
            SizedBox(
              width: 18,
              child: Text(
                number,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            SizedBox(
              width: 52,
              child: TextField(
                controller: controller,
                onChanged: (_) => onChanged(),
                textAlign: TextAlign.center,
                textInputAction: TextInputAction.next,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
                decoration: _compact(scheme).copyWith(
                  hintText: '—',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 9,
                  ),
                ),
              ),
            ),
            Container(
              width: 22,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: const BorderRadius.all(Radius.circular(10)),
              ),
              child: Text(
                unit,
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
