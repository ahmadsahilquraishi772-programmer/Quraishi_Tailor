import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:quraishi_tailor/data/measurement.dart';
import 'package:quraishi_tailor/data/tailoring_order.dart';
import 'package:quraishi_tailor/orders/order_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Builds offline PDFs for legacy, empty and complete order snapshots',
    () async {
      const customer = (
        id: 'test-customer',
        revision: 1,
        number: 1,
        name: 'احمد',
        phone: '12345',
      );
      final details = (
        garment: 'کرتی',
        quantity: 3,
        unitPriceMinor: 10025,
        deliveryDate: '2026-12-01',
        visitDate: '2026-11-28',
        collar: Collar.indian,
        sleeve: Sleeve.plain,
        hem: Hem.square,
        sandStitch: false,
        pockets: {Pocket.side},
        notes: List.filled(90, 'یادداشت سفارش').join('\n'),
      );
      for (final lengths in <Map<Measurement, double>?>[
        null,
        {},
        {for (final field in Measurement.values) field: 32.5},
      ]) {
        final bytes = await buildOrderPdf(customer, (
          id: 'test-order',
          revision: 2,
          details: details,
          measurements: lengths,
        ), PdfPageFormat.a4);
        final combined = await buildOrderPdf(
          customer,
          null,
          PdfPageFormat.a4,
          current: {Measurement.waist: 75},
          history: [
            for (final id in ['first', 'second'])
              (id: id, revision: 1, details: details, measurements: lengths),
          ],
        );
        expect(
          RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(combined)).length,
          1,
        );
        final raw = latin1.decode(bytes);
        expect(raw, startsWith('%PDF-'));
        expect(raw, contains('%%EOF'));
        expect(RegExp(r'/Type\s*/Page\b').allMatches(raw).length, equals(1));
      }
    },
  );
}
