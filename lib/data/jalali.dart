/// Solar Hijri (shamsi / هجری شمسی) calendar, as used in Afghanistan.
///
/// Pure arithmetic (33-year cycle), accurate for years 1178–1633 SH, which
/// covers every date this app will ever store. No package needed.
library;

typedef JalaliDate = ({int year, int month, int day});

/// Afghan (Dari) month names.
const afghanMonths = [
  'حمل',
  'ثور',
  'جوزا',
  'سرطان',
  'اسد',
  'سنبله',
  'میزان',
  'عقرب',
  'قوس',
  'جدی',
  'دلو',
  'حوت',
];

const _gDaysBeforeMonth = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];

JalaliDate toJalali(DateTime date) {
  final gy = date.year, gm = date.month, gd = date.day;
  final gy2 = gm > 2 ? gy + 1 : gy;
  var days =
      355666 +
      365 * gy +
      (gy2 + 3) ~/ 4 -
      (gy2 + 99) ~/ 100 +
      (gy2 + 399) ~/ 400 +
      gd +
      _gDaysBeforeMonth[gm - 1];
  var jy = -1595 + 33 * (days ~/ 12053);
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final int jm, jd;
  if (days < 186) {
    jm = 1 + days ~/ 31;
    jd = 1 + days % 31;
  } else {
    jm = 7 + (days - 186) ~/ 30;
    jd = 1 + (days - 186) % 30;
  }
  return (year: jy, month: jm, day: jd);
}

/// The Gregorian [DateTime] (local midnight) for a shamsi date.
DateTime fromJalali(int year, int month, int day) {
  final jy = year + 1595;
  var days =
      -355668 +
      365 * jy +
      (jy ~/ 33) * 8 +
      ((jy % 33) + 3) ~/ 4 +
      day +
      (month < 7 ? (month - 1) * 31 : (month - 7) * 30 + 186);
  var gy = 400 * (days ~/ 146097);
  days %= 146097;
  if (days > 36524) {
    days--;
    gy += 100 * (days ~/ 36524);
    days %= 36524;
    if (days >= 365) days++;
  }
  gy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    gy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  // Day-of-year → month/day via DateTime, which handles leap years.
  return DateTime(gy, 1, days + 1);
}

int jalaliMonthLength(int year, int month) {
  if (month < 7) return 31;
  if (month < 12) return 30;
  final a = fromJalali(year, 12, 1);
  final b = fromJalali(year + 1, 1, 1);
  return DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

/// `1405/09/02` style text for a Gregorian date.
String formatJalali(DateTime date) {
  final j = toJalali(date);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${j.year}/${two(j.month)}/${two(j.day)}';
}
