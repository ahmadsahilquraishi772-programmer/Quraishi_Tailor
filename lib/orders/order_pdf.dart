import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/customer_store.dart';
import '../data/measurement.dart';
import '../data/tailoring_order.dart';
import '../design/strings.dart';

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
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/brand/logo.png')).buffer.asUint8List(),
  );
  final document = pw.Document(
    title: customerCode(customer.number),
    author: 'Quraishi Tailor',
  );
  final plum = PdfColor.fromInt(0xff391736);
  final lavender = PdfColor.fromInt(0xfff4edf4);
  final gold = PdfColor.fromInt(0xffffd690);
  final align = tr.isFa
      ? pw.CrossAxisAlignment.end
      : pw.CrossAxisAlignment.start;
  final rtl = RegExp(r'[\u0600-\u06ff]');
  pw.Widget text(String value, {double size = 12, PdfColor? color}) => pw.Text(
    value,
    textDirection: rtl.hasMatch(value)
        ? pw.TextDirection.rtl
        : pw.TextDirection.ltr,
    style: pw.TextStyle(
      font: font,
      fontSize: size,
      color: color ?? PdfColors.black,
    ),
  );
  pw.Widget panel(List<pw.Widget> children, {bool dark = false}) =>
      pw.Container(
        padding: const pw.EdgeInsets.all(9),
        decoration: pw.BoxDecoration(
          color: dark ? plum : lavender,
          borderRadius: pw.BorderRadius.circular(9),
        ),
        child: pw.Column(crossAxisAlignment: align, children: children),
      );

  pw.Widget measurements(Map<Measurement, double>? values) => panel([
    text(
      '${tr.measurementsTab}  (${tr.unitShort(tr.unit == LengthUnit.inch)})',
      size: 15,
    ),
    if (values == null)
      text(tr.historyUnavailable)
    else
      for (final field in Measurement.active)
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey300, width: .4),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              text(values[field] == null ? '—' : tr.length(values[field]!)),
              text('${tr.n(field.index + 1)}   ${tr.measurement(field)}'),
            ],
          ),
        ),
  ]);

  final orders = [if (order != null) order, ...history];
  final sharesCurrent =
      current != null &&
      orders.isNotEmpty &&
      mapEquals(current, orders.first.measurements);
  final content = <pw.Widget>[
    pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: plum,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Row(
        children: [
          pw.Image(logo, width: 60, height: 60),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: align,
              children: [
                text('Quraishi Tailor', size: 19, color: gold),
                text(customer.name, size: 17, color: PdfColors.white),
                text(customerCode(customer.number), color: gold),
                text(customer.phone, color: PdfColors.white),
                if (gender != null)
                  text(tr.genderName(gender), color: PdfColors.white),
              ],
            ),
          ),
          if (photo != null)
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 10),
              child: pw.Image(
                pw.MemoryImage(photo),
                width: 54,
                height: 62,
                fit: pw.BoxFit.cover,
              ),
            ),
        ],
      ),
    ),
    if (current != null && !sharesCurrent) ...[
      pw.SizedBox(height: 8),
      measurements(current),
    ],
  ];
  for (final (index, item) in orders.indexed) {
    final d = item.details;
    final price = d.unitPriceMinor;
    String amount(int? value) =>
        value == null ? '—' : tr.n(OrderTerms.amount(value));
    content.addAll([
      pw.SizedBox(height: 8),
      panel([
        if (orders.length > 1)
          text('${tr.orders}  ${tr.n(index + 1)}', size: 15),
        if (d.garment != '—') text('${tr.garmentType}: ${d.garment}'),
        text(
          '${tr.priceAfn}: ${amount(price)}     ${tr.quantity}: ${tr.n(d.quantity)}     ${tr.isFa ? "مجموع" : "Total"}: ${amount(price == null ? null : price * d.quantity)}',
        ),
        text(
          '${tr.visitDate}: ${tr.date(d.visitDate)}     ${tr.deliveryDate}: ${tr.date(d.deliveryDate)}',
        ),
      ]),
      pw.SizedBox(height: 6),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 2,
            child: panel([
              text(tr.styleSection, color: gold, size: 14),
              if (d.sandStitch) text(tr.sandStitch, color: PdfColors.white),
              for (final entry in [
                (tr.collar, d.collar?.name, d.collar?.label),
                (tr.sleeve, d.sleeve?.name, d.sleeve?.label),
                (tr.hem, d.hem?.name, d.hem?.label),
                for (final p in d.pockets) (tr.pockets, p.name, p.label),
              ])
                if (entry.$2 != null)
                  text(
                    '${entry.$1}: ${tr.styleName(entry.$2!, entry.$3!)}',
                    color: PdfColors.white,
                  ),
            ], dark: true),
          ),
          pw.SizedBox(width: 6),
          pw.Expanded(flex: 3, child: measurements(item.measurements)),
        ],
      ),
      if (d.notes.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        panel([text(tr.notes, size: 14), text(d.notes)]),
      ],
    ]);
  }
  document.addPage(
    pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(18),
      build: (_) => pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        alignment: pw.Alignment.topCenter,
        child: pw.SizedBox(
          width: format.width - 36,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: content,
          ),
        ),
      ),
    ),
  );
  return document.save();
}
