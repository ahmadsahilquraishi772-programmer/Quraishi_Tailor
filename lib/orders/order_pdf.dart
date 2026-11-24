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
  TailoringOrder order,
  PdfPageFormat format, {
  Uint8List? photo,
}) async {
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
  );
  final document = pw.Document(
    title: 'Order ${order.id}',
    author: 'Quraishi Tailor',
  );
  final details = order.details;
  final lengths = order.measurements;
  final fields = Measurement.values
      .where(
        (f) =>
            f != Measurement.trouserLength ||
            (lengths?.containsKey(f) ?? false),
      )
      .toList();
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
        pw.Center(
          child: pw.Column(
            children: [
              line('Quraishi Tailor', size: 26),
              line('برگهٔ اندازه و سفارش مشتری', size: 16),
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
                  line('نام مشتری: ${customer.name}'),
                  line(customerCode(customer.number)),
                  line('نمبر تماس: ${customer.phone}'),
                  line('نوع لباس: ${details.garment}'),
                ],
              ),
            ),
          ],
        ),
        line(
          'تعداد: ${details.quantity}    قیمت واحد: ${price == null ? "—" : OrderTerms.amount(price)}    مجموع (افغانی): ${price == null ? "—" : OrderTerms.amount(price * details.quantity)}',
        ),
        line(
          'تاریخ مراجعه: ${withShamsi(details.visitDate)}    تاریخ اخذ: ${withShamsi(details.deliveryDate)}',
        ),
        pw.SizedBox(height: 8),
        if (lengths == null)
          line('اندازه‌های این سفارش در دسترس نیست')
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
                          ['cm', 'اندازه', 'شماره'],
                          for (final field in group)
                            [
                              lengths[field]?.toString().replaceFirst(
                                    RegExp(r'\.0$'),
                                    '',
                                  ) ??
                                  '—',
                              field.label,
                              (fields.indexOf(field) + 1).toString(),
                            ],
                        ])
                          pw.TableRow(
                            decoration: pw.BoxDecoration(
                              color: row.last == 'شماره'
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
        heading('فرمایشات'),
        line(
          [
            details.collar?.label,
            details.sleeve?.label,
            ...details.pockets.map((p) => p.label),
            details.hem?.label,
          ].nonNulls.join('، '),
        ),
        line(details.notes.isEmpty ? '—' : details.notes),
      ],
    ),
  );
  return document.save();
}
