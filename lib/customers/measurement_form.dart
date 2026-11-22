import 'package:material_ui/material_ui.dart';

import '../data/customer_store.dart';
import '../data/measurement.dart';

class MeasurementForm extends StatefulWidget {
  const MeasurementForm({
    super.key,
    required this.customer,
    required this.store,
    required this.onClose,
  });
  final CustomerRecord customer;
  final CustomerStore store;
  final VoidCallback onClose;
  @override
  State<MeasurementForm> createState() => _MeasurementFormState();
}

class _MeasurementFormState extends State<MeasurementForm> {
  final inputs = {
    for (final field in Measurement.values) field: TextEditingController(),
  };
  final canonical = <Measurement, double>{};
  final edited = <Measurement>{};
  var unit = LengthUnit.cm;
  String error = '';
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    try {
      canonical.addAll(widget.store.measurements(widget.customer.id));
      display();
      loaded = true;
    } on Exception {
      error = 'Could not load measurements. Close and try again.';
    }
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

  bool collect() {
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
        setState(
          () => error = '${field.label}: enter a positive decimal number.',
        );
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

  void save() {
    if (!collect()) return;
    try {
      widget.store.saveMeasurements(widget.customer, canonical);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Measurements saved on this device.')),
      );
      widget.onClose();
    } on StateError {
      setState(
        () => error = 'Customer changed. Cancel and reopen the latest record.',
      );
    } on Exception {
      setState(
        () =>
            error = 'Could not save measurements. Your entries are still here.',
      );
    }
  }

  @override
  void dispose() {
    for (final input in inputs.values) {
      input.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.customer.name, style: Theme.of(context).textTheme.titleLarge),
      if (loaded) ...[
        DropdownButton<LengthUnit>(
          value: unit,
          items: [
            for (final option in LengthUnit.values)
              DropdownMenuItem(
                value: option,
                child: Text(option == LengthUnit.cm ? 'Centimeters' : 'Inches'),
              ),
          ],
          onChanged: (next) {
            if (next != null && next != unit && collect()) {
              setState(() {
                unit = next;
                display();
              });
            }
          },
        ),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final entry in inputs.entries)
                SizedBox(
                  width: constraints.maxWidth < 550
                      ? constraints.maxWidth
                      : (constraints.maxWidth - 12) / 2,
                  child: TextField(
                    controller: entry.value,
                    onChanged: (_) => edited.add(entry.key),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: entry.key.label,
                      suffixText: unit.name,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      if (error.isNotEmpty) Semantics(liveRegion: true, child: Text(error)),
      if (loaded)
        FilledButton(onPressed: save, child: const Text('Save measurements')),
      TextButton(onPressed: widget.onClose, child: const Text('Cancel')),
    ],
  );
}
