import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

class SectionPanel extends StatelessWidget {
  const SectionPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: Design.radius,
      color: Theme.of(context).colorScheme.surfaceContainer,
    ),
    child: Padding(padding: const EdgeInsets.all(Design.inset), child: child),
  );
}

class ChoiceField<T> extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.name,
    required this.onChanged,
  });
  final String label;
  final T value;
  final Iterable<T> options;
  final String Function(T) name;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(labelText: label),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        isExpanded: true,
        value: value,
        isDense: true,
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(name(option))),
        ],
        onChanged: onChanged == null
            ? null
            : (next) {
                if (next != null) onChanged!(next);
              },
      ),
    ),
  );
}

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, required this.label, required this.height});
  final String label;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    liveRegion: true,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: Design.radius,
      ),
    ),
  );
}
