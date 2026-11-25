import 'numeric_input.dart';
import 'measurement.dart';

enum Collar {
  pakistani('پاکستانی'),
  indian('هندی'),
  arabic('عربی'),
  reverse('چپه یخن');

  const Collar(this.label);
  final String label;
}

enum Sleeve {
  cuffed('کفدار'),
  plain('ساده');

  const Sleeve(this.label);
  final String label;
}

enum Hem {
  round('گول'),
  square('چهار کنج'),
  pleated('تریسدار');

  const Hem(this.label);
  final String label;
}

enum Pocket {
  side('جیب بغل'),
  front('جیب پیشرو');

  const Pocket(this.label);
  final String label;
}

typedef OrderDetails = ({
  String garment,
  int quantity,
  int? unitPriceMinor,
  String? deliveryDate,
  String? visitDate,
  String notes,
  Collar? collar,
  Sleeve? sleeve,
  Hem? hem,
  bool sandStitch,
  Set<Pocket> pockets,
});
typedef TailoringOrder = ({
  String id,
  int revision,
  OrderDetails details,
  Map<Measurement, double>? measurements,
});

abstract final class OrderTerms {
  static const maxQuantity = 9999;
  static const maxPrice = 9999999999;
  static int parseQuantity(String text) {
    final digits = normalizeNumber(text);
    final count = int.tryParse(digits);
    if (!RegExp(r'^\d{1,4}$').hasMatch(digits) || count == null || count < 1) {
      throw const FormatException('Quantity must be 1–9999.');
    }
    return count;
  }

  static int? parsePrice(String text) {
    final digits = normalizeNumber(text);
    if (digits.isEmpty) return null;
    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(digits)) {
      throw const FormatException(
        'Enter a non-negative unit price with at most two decimals (up to 99999999.99 AFN).',
      );
    }
    final parts = digits.split('.');
    return int.parse(parts.first) * 100 +
        (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
  }

  static String amount(int minor) {
    final whole = minor ~/ 100;
    final fraction = minor % 100;
    if (fraction == 0) return whole.toString();
    return '$whole.${fraction.toString().padLeft(2, '0')}';
  }
  static String date(DateTime day) => day.toIso8601String().split('T').first;
  static void validate(OrderDetails details) {
    final price = details.unitPriceMinor;
    if (details.quantity < 1 ||
        details.quantity > maxQuantity ||
        (price != null && (price < 0 || price > maxPrice))) {
      throw const FormatException('Invalid quantity or unit price.');
    }
    validateDates(details.visitDate, details.deliveryDate);
  }

  static void validateDates(String? visit, String? delivery) {
    for (final day in [visit, delivery].nonNulls) {
      final parsed = DateTime.tryParse(day);
      if (parsed == null ||
          !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day) ||
          date(parsed) != day) {
        throw const FormatException('Invalid calendar date.');
      }
    }
    if (visit != null && delivery != null && visit.compareTo(delivery) > 0) {
      throw const FormatException('Delivery cannot be before the visit.');
    }
  }
}
