import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/jalali.dart';
import 'package:quraishi_tailor/design/strings.dart';

void main() {
  test('Converts known Gregorian dates to shamsi', () {
    expect(toJalali(DateTime(2025, 3, 21)), (year: 1404, month: 1, day: 1));
    expect(toJalali(DateTime(2026, 3, 21)), (year: 1405, month: 1, day: 1));
    expect(toJalali(DateTime(2025, 12, 31)), (year: 1404, month: 10, day: 10));
    expect(toJalali(DateTime(2026, 11, 23)), (year: 1405, month: 9, day: 2));
    expect(formatJalali(DateTime(2025, 12, 31)), '1404/10/10');
  });

  test('Shamsi and Gregorian convert back and forth for 150 years', () {
    for (
      var day = DateTime.utc(1950);
      day.isBefore(DateTime.utc(2100));
      day = day.add(const Duration(days: 1))
    ) {
      final j = toJalali(day);
      final back = fromJalali(j.year, j.month, j.day);
      expect((back.year, back.month, back.day), (day.year, day.month, day.day));
    }
  });

  test('Month lengths follow the shamsi calendar', () {
    expect(jalaliMonthLength(1404, 1), 31);
    expect(jalaliMonthLength(1404, 7), 30);
    expect(jalaliMonthLength(1403, 12), 30); // leap year
    expect(jalaliMonthLength(1404, 12), 29);
  });

  test('Persian UI shows shamsi dates with Persian digits', () {
    expect(const Tr(AppLanguage.fa).date('2025-12-31'), '۱۴۰۴/۱۰/۱۰');
    expect(const Tr(AppLanguage.en).date('2025-12-31'), '2025-12-31');
  });
}
