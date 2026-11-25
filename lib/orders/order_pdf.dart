import '../design/strings.dart';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/customer_store.dart';
import '../data/jalali.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';

/// `2026-11-23 (1405/09/02)`: Gregorian with its shamsi equivalent.
String withShamsi(String? iso) {
  if (iso == null) return 'Not set';
  final day = DateTime.tryParse(iso);
  return day == null ? iso : '$iso (${formatJalali(day)})';
}

Future<Uint8List> buildOrderPdf(
  CustomerRecord customer,
  TailoringOrder? order,
  PdfPageFormat format, {
  Uint8List? photo,
  Tr tr = const Tr(AppLanguage.fa),
  List<TailoringOrder> history = const [],
  Map<Measurement, double>? current,
  Gender? gender,
}) async {
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
  );
  final document = pw.Document(
    title: customerCode(customer.number),
    author: 'Quraishi Tailor',
  );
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
  if (current != null)
    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        build: (_) => [
          heading('Quraishi Tailor'),
          line(customer.name),
          line(customerCode(customer.number)),
          line(customer.phone),
          if (gender != null) line(tr.genderName(gender)),
          if (photo != null) pw.Image(pw.MemoryImage(photo), height: 60),
          heading(tr.measurementsTab),
          for (final f in Measurement.active)
            if (current[f] case final cm?)
              line(
                tr.measurement(f) +
                    '  ' +
                    tr.length(cm) +
                    ' ' +
                    tr.unitShort(tr.unit == LengthUnit.inch),
              ),
        ],
      ),
    );
  for (final item in [if (order != null) order, ...history]) {
    final details = item.details,
        lengths = item.measurements,
        price = details.unitPriceMinor;
    final fields = Measurement.active;
    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        footer: (context) => line(
          'Quraishi Tailor  |  ${context.pageNumber} / ${context.pagesCount}',
        ),
        build: (context) => [
          pw.Center(
            child: pw.Column(
              children: [
                line('Quraishi Tailor', size: 26),
                line(
                  tr.isFa
                      ? 'برگهٔ اندازه و سفارش مشتری'
                      : 'Customer measurement and order report',
                  size: 16,
                ),
              ],
            ),
          ),
          pw.Divider(color: PdfColors.purple800),
          pw.Row(
            children: [
              if (photo != null)
                pw.Image(
                  pw.MemoryImage(photo),
                  width: 58,
                  height: 58,
                  fit: pw.BoxFit.cover,
                ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    line('${tr.customerName}: ${customer.name}'),
                    line(customerCode(customer.number)),
                    line('${tr.phone}: ${customer.phone}'),
                    if (details.garment != '—')
                      line('${tr.garmentType}: ${details.garment}'),
                  ],
                ),
              ),
            ],
          ),
          line(
            '${tr.quantity}: ${details.quantity}    ${tr.priceAfn}: ${price == null ? "—" : OrderTerms.amount(price)}    ${tr.isFa ? 'مجموع' : 'Total'}: ${price == null ? "—" : OrderTerms.amount(price * details.quantity)}',
          ),
          line(
            '${tr.visitDate}: ${withShamsi(details.visitDate)}    ${tr.deliveryDate}: ${withShamsi(details.deliveryDate)}',
          ),
          pw.SizedBox(height: 8),
          if (lengths == null)
            line(tr.historyUnavailable)
          else
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                for (final group in [fields.skip(9), fields.take(9)])
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Table(
                        border: pw.TableBorder.all(
                          color: PdfColors.grey400,
                          width: .6,
                        ),
                        children: [
                          for (final row in [
                            [
                              tr.unit == LengthUnit.inch ? 'in' : 'cm',
                              tr.isFa ? 'اندازه' : 'Size',
                              tr.isFa ? 'شماره' : 'No.',
                            ],
                            for (final field in group)
                              [
                                lengths[field] == null
                                    ? '—'
                                    : tr.length(lengths[field]!),
                                tr.measurement(field),
                                (fields.indexOf(field) + 1).toString(),
                              ],
                          ])
                            pw.TableRow(
                              decoration: pw.BoxDecoration(
                                color: row.last == (tr.isFa ? 'شماره' : 'No.')
                                    ? PdfColors.orange100
                                    : PdfColors.grey100,
                              ),
                              children: [
                                for (final cell in row)
                                  pw.Center(child: line(cell, size: 11)),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          heading(tr.notes),
          line(
            [
              if (details.sandStitch) tr.sandStitch,
              if (details.collar case final style?)
                tr.styleName(style.name, style.label),
              if (details.sleeve case final style?)
                tr.styleName(style.name, style.label),
              ...details.pockets.map((p) => tr.styleName(p.name, p.label)),
              if (details.hem case final style?)
                tr.styleName(style.name, style.label),
            ].nonNulls.join('، '),
          ),
          line(details.notes.isEmpty ? '—' : details.notes),
        ],
      ),
    );
  }
  return document.save();
}
