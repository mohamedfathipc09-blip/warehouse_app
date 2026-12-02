import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../domain/purchase_request.dart';

pw.MemoryImage? _decodeImage(String? b64) {
  if (b64 == null || b64.trim().isEmpty) return null;
  try {
    final clean = b64.contains(',') ? b64.split(',').last : b64;
    return pw.MemoryImage(base64Decode(clean.trim()));
  } catch (_) {
    return null;
  }
}

/// Builds the supplier-facing purchase-order PDF (A5, RTL, Cairo).
/// No internal prices or costs are included by design.
Future<Uint8List> buildPurchaseOrderPdf(
  PurchaseRequest r, {
  Map<String, String> images = const {},
}) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));

  String two(int n) => n.toString().padLeft(2, '0');
  String fmtD(DateTime t) => '${t.year}/${two(t.month)}/${two(t.day)}';

  pw.Widget row(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(v, style: pw.TextStyle(font: font, fontSize: 11)),
            pw.Text(k,
                style: pw.TextStyle(
                    font: font, fontSize: 11, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  pw.MemoryImage? resolveItemImage(RequestItem i) {
    for (final id in i.images) {
      final img = _decodeImage(images[id]);
      if (img != null) return img;
    }
    return null;
  }

  pw.Widget headerCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
              font: font, fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      );

  pw.Widget textCell(String text, {pw.TextAlign align = pw.TextAlign.right}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(font: font, fontSize: 10),
        ),
      );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(20),
      footer: (c) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            pw.Text('توقيع المورد: ....................',
                style: pw.TextStyle(font: font, fontSize: 10)),
            pw.Text('توقيع مدير المستودع: ....................',
                style: pw.TextStyle(font: font, fontSize: 10)),
          ],
        ),
      ),
      build: (c) => [
        pw.Center(
          child: pw.Text('أمر شراء',
              style: pw.TextStyle(
                  font: font, fontSize: 18, fontWeight: pw.FontWeight.bold)),
        ),
        pw.SizedBox(height: 4),
        pw.Center(
          child: pw.Text('مستودع الشركة - Fast Buildings',
              style: pw.TextStyle(
                  font: font, fontSize: 10, color: PdfColors.grey700)),
        ),
        pw.Divider(height: 16),
        row('رقم الطلب', r.requestNumber),
        if (r.createdAt != null) row('التاريخ', fmtD(r.createdAt!)),
        row('الأهمية', RequestPriority.label(r.priority)),
        row('الحالة', RequestStatus.label(r.status)),
        if (r.supplier.isNotEmpty) row('المورد', r.supplier),
        if (r.expectedDate != null)
          row('التسليم المتوقع', fmtD(r.expectedDate!)),
        if (r.note.trim().isNotEmpty) row('ملاحظة', r.note),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.7),
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: pw.FixedColumnWidth(52),
            1: pw.FlexColumnWidth(3),
            2: pw.FlexColumnWidth(1.2),
            3: pw.FlexColumnWidth(1),
            4: pw.FlexColumnWidth(1.8),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey300),
              children: [
                headerCell('الصورة'),
                headerCell('الصنف'),
                headerCell('الوحدة'),
                headerCell('الكمية'),
                headerCell('ملاحظة'),
              ],
            ),
            for (final i in r.items)
              pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Center(
                      child: () {
                        final img = resolveItemImage(i);
                        if (img == null) {
                          return pw.Text('-',
                              style: pw.TextStyle(
                                  font: font,
                                  fontSize: 10,
                                  color: PdfColors.grey500));
                        }
                        return pw.Container(
                          width: 42,
                          height: 42,
                          alignment: pw.Alignment.center,
                          child: pw.Image(img, fit: pw.BoxFit.contain),
                        );
                      }(),
                    ),
                  ),
                  textCell(i.name),
                  textCell(i.unit, align: pw.TextAlign.center),
                  textCell('${i.qty}', align: pw.TextAlign.center),
                  textCell(i.note),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.Text('إجمالي الأصناف: ${r.items.length}',
              style: pw.TextStyle(
                  font: font, fontSize: 11, fontWeight: pw.FontWeight.bold)),
        ),
      ],
    ),
  );

  final Uint8List bytes = await doc.save();
  return bytes;
}

/// Builds the PDF and shares/downloads it. On the web there is no share
/// sheet for files, so the PDF is downloaded with FileSaver instead (same
/// as the withdrawal receipt).
Future<void> sharePurchaseOrderPdf(
  PurchaseRequest r, {
  Map<String, String> images = const {},
}) async {
  final bytes = await buildPurchaseOrderPdf(r, images: images);
  final name = 'purchase_order_${r.requestNumber}';
  if (kIsWeb) {
    await FileSaver.instance.saveFile(
        name: name, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
    return;
  }
  await Share.shareXFiles(
    [XFile.fromData(bytes, name: '$name.pdf', mimeType: 'application/pdf')],
    text: 'أمر شراء ${r.requestNumber}',
  );
}