import 'package:flutter_test/flutter_test.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/data/measurement.dart';
import 'package:quraishi_tailor/data/tailoring_order.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('Visit and delivery allow same-day or unknown dates but reject invalid timelines', () {
    OrderTerms.validateDates('2028-02-29', '2028-02-29');
    OrderTerms.validateDates(null, '2028-02-29');
    OrderTerms.validateDates('2028-02-29', null);
    expect(
      () => OrderTerms.validateDates('2028-03-01', '2028-02-29'),
      throwsFormatException,
    );
    expect(
      () => OrderTerms.validateDates('2027-02-29', null),
      throwsFormatException,
    );
  });
  test('Prices use exact minor units and accept Dari input', () {
    expect(OrderTerms.parsePrice('۱۲٫۰۵'), 1205);
    expect(OrderTerms.amount(OrderTerms.parsePrice('۲۵۰۰')!), '2500');
    expect(OrderTerms.amount(OrderTerms.parsePrice('2500.00')! * 2), '5000');
    expect(OrderTerms.amount(OrderTerms.parsePrice('0.10')! * 3), '0.30');
    expect(OrderTerms.parseQuantity('۳'), 3);
    expect(() => OrderTerms.parsePrice('1.001'), throwsFormatException);
    expect(() => OrderTerms.parseQuantity('0'), throwsFormatException);
  });
  test('Version 3 migration preserves an existing pending order', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    db.execute("""
      CREATE TABLE tailoring_orders(owner TEXT,customer TEXT,id TEXT,revision INTEGER,pending INTEGER,garment TEXT,notes TEXT,collar TEXT,sleeve TEXT,hem TEXT,pockets TEXT);
      CREATE TABLE customers(owner TEXT,name TEXT,id TEXT);
      INSERT INTO tailoring_orders VALUES('owner','customer','legacy',7,1,'Coat','Original note',NULL,NULL,NULL,'');
      PRAGMA user_version=3;
    """);
    final order = CustomerStore(db, 'owner').orders('customer').single;
    expect(order.revision, 7);
    expect(order.details.notes, 'Original note');
    expect(order.measurements, isNull);
    expect(order.details.quantity, 1);
    expect(order.details.unitPriceMinor, isNull);
    expect(order.details.deliveryDate, isNull);
    expect(order.details.visitDate, isNull);
    expect(
      db.select('SELECT pending FROM tailoring_orders').single['pending'],
      1,
    );
  });
  test(
    'Order details stay separate by order, customer, account and revision',
    () {
      final db = sqlite3.openInMemory();
      addTearDown(db.close);
      final store = CustomerStore(db, 'owner');
      final customer = store.save(name: 'Example', phone: '');
      final second = store.save(name: 'Second', phone: '');
      final stranger = CustomerStore(db, 'other');
      const details = (
        garment: 'Coat',
        quantity: 3,
        unitPriceMinor: 12345,
        deliveryDate: '2028-02-29',
        visitDate: '2028-02-27',
        notes: 'یادداشت\nدوم',
        collar: Collar.indian,
        sleeve: Sleeve.cuffed,
        hem: Hem.round,
        sandStitch: false,
        pockets: {Pocket.side, Pocket.front},
      );
      const plain = (
        garment: 'Shirt',
        quantity: 1,
        unitPriceMinor: null,
        deliveryDate: null,
        visitDate: null,
        notes: '',
        collar: null,
        sleeve: null,
        hem: null,
        sandStitch: false,
        pockets: <Pocket>{},
      );
      store.saveOrder(customer.id, details);
      final first = store.orders(customer.id).single;
      expect(first.measurements, isEmpty);
      final measured = store.saveMeasurements(customer, {
        Measurement.chest: 95.5,
      });
      store.saveOrder(customer.id, plain);
      store.saveMeasurements(measured, {Measurement.chest: 101});
      expect(store.orders(customer.id).first.measurements, {
        Measurement.chest: 95.5,
      });
      expect(store.orders(customer.id).last.details.notes, details.notes);
      expect(first.details.collar, Collar.indian);
      expect(first.details.quantity, 3);
      expect(first.details.unitPriceMinor, 12345);
      expect(first.details.deliveryDate, '2028-02-29');
      expect(first.details.visitDate, '2028-02-27');
      expect(first.details.pockets, details.pockets);
      expect(first.details.sleeve, Sleeve.cuffed);
      expect(first.details.hem, Hem.round);
      expect(stranger.orders(customer.id), isEmpty);
      expect(
        () => stranger.saveOrder(customer.id, plain),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => store.saveOrder(second.id, plain, original: first),
        throwsStateError,
      );
      store.saveOrder(customer.id, plain, original: first);
      expect(
        () => store.saveOrder(customer.id, details, original: first),
        throwsStateError,
      );
      expect(store.orders(customer.id).last.revision, 2);
      expect(store.orders(customer.id).last.measurements, isEmpty);
      expect(store.orders(customer.id).last.details.deliveryDate, isNull);
      expect(store.orders(customer.id).last.details.visitDate, isNull);
      expect(store.orders(customer.id).last.details.unitPriceMinor, isNull);
      expect(store.orders(customer.id).first.revision, 1);
      expect(store.pendingCount, 4);
      expect(
        store.search(query: customer.id.toUpperCase()).single.id,
        customer.id,
      );
      expect(stranger.search(query: customer.id), isEmpty);
    },
  );
}
