import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/customer_store.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';

Future<Uint8List> buildOrderPdf(
  CustomerRecord customer,
  TailoringOrder order,
  PdfPageFormat format,
) async {
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
  );
  final document = pw.Document(
    title: 'Order ${order.id}',
    author: 'Quraishi Tailor',
  );
  final details = order.details;
  final lengths = order.measurements;
  final price = details.unitPriceMinor;
  final rtl = RegExp(r'[\u0600-\u06ff]');
  pw.Widget line(String value, {double size = 12}) => pw.Text(
    value,
    textDirection: rtl.hasMatch(value)
        ? pw.TextDirection.rtl
        : pw.TextDirection.ltr,
    overflow: pw.TextOverflow.span,
    style: pw.TextStyle(font: font, fontSize: size),
  );
  pw.Widget heading(String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 8),
    child: line(value, size: 16),
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: format,
      footer: (context) => line(
        'Quraishi Tailor  |  ${context.pageNumber} / ${context.pagesCount}',
      ),
      build: (context) => [
        line('Quraishi Tailor', size: 22),
        line('Order: ${order.id}   |   Revision: ${order.revision}'),
        heading('Customer'),
        line(customer.name),
        line('ID: ${customer.id}'),
        if (customer.phone.isNotEmpty) line('Phone: ${customer.phone}'),
        heading('Order details'),
        line(details.garment),
        line('Quantity: ${details.quantity}'),
        line(
          'Unit price: ${price == null ? "Not set" : "${OrderTerms.amount(price)} AFN"}',
        ),
        line(
          'Total: ${price == null ? "Not set" : "${OrderTerms.amount(price * details.quantity)} AFN"}',
        ),
        line('Visit: ${details.visitDate ?? "Not set"}'),
        line('Delivery: ${details.deliveryDate ?? "Not set"}'),
        heading('Clothing options'),
        line('یخن: ${details.collar?.label ?? "—"}'),
        line('آستین: ${details.sleeve?.label ?? "—"}'),
        line('دامن: ${details.hem?.label ?? "—"}'),
        line(
          'جیب: ${details.pockets.isEmpty ? "—" : details.pockets.map((item) => item.label).join("، ")}',
        ),
        heading('Measurements at order creation (cm)'),
        if (lengths == null)
          line('Historical measurements unavailable for this order.')
        else if (lengths.isEmpty)
          line('No measurements recorded at order creation.')
        else
          for (final field in Measurement.values)
            line('${field.label}: ${lengths[field] ?? "—"}'),
        heading('Notes'),
        line(details.notes.isEmpty ? '—' : details.notes),
      ],
    ),
  );
  return document.save();
}
