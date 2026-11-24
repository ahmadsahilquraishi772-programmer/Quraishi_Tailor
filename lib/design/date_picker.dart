import 'package:material_ui/material_ui.dart';

import '../data/jalali.dart';
import 'components.dart';
import 'strings.dart';

/// Shamsi calendar in Persian mode, the standard Material picker in English.
Future<DateTime?> pickAppDate(BuildContext context, DateTime initial) {
  if (!Tr.of(context).isFa) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
    );
  }
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _ShamsiPicker(initial: initial),
  );
}

class _ShamsiPicker extends StatefulWidget {
  const _ShamsiPicker({required this.initial});
  final DateTime initial;

  @override
  State<_ShamsiPicker> createState() => _ShamsiPickerState();
}

class _ShamsiPickerState extends State<_ShamsiPicker> {
  late JalaliDate selected = toJalali(widget.initial);
  late int year = selected.year;
  late int month = selected.month;

  void shift(int months) => setState(() {
    final index = year * 12 + (month - 1) + months;
    year = index ~/ 12;
    month = index % 12 + 1;
  });

  void goToday() {
    final now = toJalali(DateTime.now());
    setState(() {
      selected = now;
      year = now.year;
      month = now.month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = brandOf(context);
    final length = jalaliMonthLength(year, month);
    // Persian weeks start on Saturday: Saturday → 0 … Friday → 6.
    final lead = (fromJalali(year, month, 1).weekday + 1) % 7;
    final today = toJalali(DateTime.now());

    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      title: Text(
        '${tr.n(selected.day)} ${afghanMonths[selected.month - 1]} '
        '${tr.n(selected.year)}',
        textAlign: TextAlign.center,
      ),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: tr.previousMonth,
                  onPressed: () => shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '${afghanMonths[month - 1]} ${tr.n(year)}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: tr.nextMonth,
                  onPressed: () => shift(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            Row(
              children: [
                for (final name in tr.weekdays)
                  Expanded(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (var day = 1; day <= length; day++)
                  _DayCell(
                    label: tr.n(day),
                    selected:
                        selected ==
                        (year: year, month: month, day: day),
                    today: today == (year: year, month: month, day: day),
                    gradient: brand.linear,
                    onTap: () => setState(
                      () => selected = (year: year, month: month, day: day),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: goToday, child: Text(tr.today)),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            fromJalali(selected.year, selected.month, selected.day),
          ),
          child: Text(tr.ok),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.label,
    required this.selected,
    required this.today,
    required this.gradient,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final bool today;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: selected ? gradient : null,
            border: today && !selected
                ? Border.all(color: scheme.primary)
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : scheme.onSurface,
                fontWeight: selected || today
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
