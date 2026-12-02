import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr/qr.dart';

import '../../inventory/domain/models.dart';
import 'receipt_pdf.dart';

/// Builds a printable A4 PDF of QR stickers for [items] (3 x 5 grid per page).
Future<void> saveItemsQrPdf(List<Item> items) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo.ttf'));

  pw.Widget qrImage(String data, double size) {
    final code = QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M);
    final q = QrImage(code);
    return pw.CustomPaint(
      size: PdfPoint(size, size),
      painter: (c, s) {
        final n = q.moduleCount;
        final m = size / n;
        c.setFillColor(PdfColors.white);
        c.drawRect(0, 0, size, size);
        c.fillPath();
        c.setFillColor(PdfColors.black);
        for (var x = 0; x < n; x++) {
          for (var y = 0; y < n; y++) {
            if (q.isDark(y, x)) {
              c.drawRect(x * m, y * m, m, m);
            }
          }
        }
        c.fillPath();
      },
    );
  }

  pw.Widget sticker(Item it) => pw.Container(
        width: 180, height: 130,
        margin: const pw.EdgeInsets.all(4),
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400),
            borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
          qrImage(itemQrCode(it.id), 74),
          pw.SizedBox(height: 4),
          pw.Text(it.name,
              textAlign: pw.TextAlign.center,
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
              style: pw.TextStyle(font: font, fontSize: 10)),
          pw.Text(it.unit,
              style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey700)),
        ]),
      );

  final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    textDirection: pw.TextDirection.rtl,
    margin: const pw.EdgeInsets.all(16),
    header: (c) => pw.Text('ملصقات QR للأصناف - مستودع الشركة',
        style: pw.TextStyle(font: font, fontSize: 13)),
    build: (c) => [
      pw.Wrap(alignment: pw.WrapAlignment.center, children: [for (final it in items) sticker(it)]),
    ],
  ));
  await FileSaver.instance.saveFile(
      name: 'items_qr_${DateTime.now().millisecondsSinceEpoch}',
      bytes: await doc.save(),
      fileExtension: 'pdf',
      mimeType: MimeType.pdf);
}
