import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../data/customer_store.dart';
import '../data/tailoring_order.dart';
import 'order_pdf.dart';
import 'pdf_file_export.dart';

class OrderPdfScreen extends StatefulWidget {
  const OrderPdfScreen({
    super.key,
    required this.customer,
    required this.order,
  });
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
    setState(() => saving = true);
    try {
      final bytes = await generate(format);
      if (!mounted) return;
      final saved = await exportPdfFile(filename, bytes);
      if (mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF saved to the selected location.')),
        );
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the PDF. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Order PDF')),
    body: kIsWeb ? Center(
      child: FilledButton.icon(
        icon: const Icon(Icons.download),
        label: const Text('Download order PDF'),
        onPressed: saving ? null : () => save(context,
          (format) => buildOrderPdf(widget.customer, widget.order, format),
          PdfPageFormat.a4),
      ),
    ) : PdfPreview(
      initialPageFormat: PdfPageFormat.a4,
      canDebug: false,
      pdfFileName: filename,
      actions: [
        if (!kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.windows))
          Tooltip(
            message: 'Save PDF to device',
            child: PdfPreviewAction(
              icon: const Icon(Icons.save_alt),
              onPressed: saving ? null : save,
            ),
          ),
      ],
      build: (format) => buildOrderPdf(widget.customer, widget.order, format),
      onError: (_, _) => const Center(
        child: Text('Could not prepare the PDF. Close and try again.'),
      ),
    ),
  );
}
