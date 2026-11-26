import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../data/customer_store.dart';
import '../data/tailoring_order.dart';
import '../design/components.dart';
import '../design/strings.dart';
import 'order_pdf.dart';
import 'pdf_file_export.dart';

class OrderPdfScreen extends StatefulWidget {
  const OrderPdfScreen({
    super.key,
    required this.customer,
    required this.order,
    this.photo,
    this.gender,
  });
  final Uint8List? photo;
  final Gender? gender;
  final CustomerRecord customer;
  final TailoringOrder order;
  @override
  State<OrderPdfScreen> createState() => _OrderPdfScreenState();
}

class _OrderPdfScreenState extends State<OrderPdfScreen> {
  bool saving = false;
  String get filename => 'order-${widget.order.id}.pdf';

  Future<void> save(
    BuildContext _,
    LayoutCallback generate,
    PdfPageFormat format,
  ) async {
    if (saving) return;
    final tr = Tr.of(context);
    setState(() => saving = true);
    try {
      final bytes = await generate(format);
      if (!mounted) return;
      final saved = await exportPdfFile(filename, bytes);
      if (mounted && saved) {
        showNotice(context, tr.pdfSaved);
      }
    } on Exception {
      if (mounted) {
        showNotice(context, tr.pdfSaveFailed);
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr.orderPdf)),
      body: PdfPreview(
        initialPageFormat: PdfPageFormat.a4,
        canDebug: false,
        canChangePageFormat: false,
        canChangeOrientation: false,
        pdfFileName: filename,
        actions: [
          if (kIsWeb ||
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.windows))
            Tooltip(
              message: tr.savePdf,
              child: PdfPreviewAction(
                icon: const Icon(Icons.save_alt),
                onPressed: saving ? null : save,
              ),
            ),
        ],
        build: (format) => buildOrderPdf(
          widget.customer,
          widget.order,
          format,
          photo: widget.photo,
          gender: widget.gender,
          tr: tr,
        ),
        onError: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr.pdfPrepareFailed),
              FilledButton.icon(
                icon: const Icon(Icons.download),
                label: Text(tr.downloadPdf),
                onPressed: saving
                    ? null
                    : () => save(
                        context,
                        (format) => buildOrderPdf(
                          widget.customer,
                          widget.order,
                          format,
                          photo: widget.photo,
                          gender: widget.gender,
                          tr: tr,
                        ),
                        PdfPageFormat.a4,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
