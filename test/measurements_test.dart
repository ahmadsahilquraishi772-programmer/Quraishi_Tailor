import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/data/measurement.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test(
    'All 17 fields round trip, stale and cross-owner edits are rejected',
    () {
      final db = sqlite3.openInMemory();
      addTearDown(db.close);
      final store = CustomerStore(db, 'owner');
      final other = CustomerStore(db, 'other');
      final customer = store.save(name: 'Sample', phone: '');
      final values = {
        for (final field in Measurement.values) field: (field.index + 1.5),
      };
      expect(values.length, 17);
      final updated = store.saveMeasurements(customer, values);
      expect(store.measurements(customer.id), values);
      expect(other.measurements(customer.id), isEmpty);
      expect(() => other.saveMeasurements(updated, {}), throwsStateError);
      expect(() => store.saveMeasurements(customer, {}), throwsStateError);
      expect(store.pendingCount, 1);
      store.saveMeasurements(updated, {Measurement.waist: 75});
      expect(store.measurements(customer.id), {Measurement.waist: 75});
    },
  );
  test('Unit conversion accepts Dari decimals and rejects invalid lengths', () {
    expect(LengthUnit.inch.parse('۲٫۵'), closeTo(6.35, 1e-10));
    for (final value in ['NaN', '-2', '0', '1x']) {
      expect(() => LengthUnit.cm.parse(value), throwsFormatException);
    }
  });
}
