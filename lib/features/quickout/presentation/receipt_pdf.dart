import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;



/// A confirmed batch withdrawal, used to build the PDF receipt.
class ReceiptData {
  const ReceiptData({
    required this.receiptId,
    required this.project,
    required this.byName,
    required this.ts,
    required this.lines,
    this.note = '',
  });
  final String receiptId;
  final String project;
  final String byName;
  final DateTime ts;
  final List<ReceiptLine> lines;
  final String note;
}

class ReceiptLine {
  const ReceiptLine(this.name, this.unit, this.qty);
  final String name;
  final String unit;
  final int qty;
}

/// Builds the withdrawal receipt PDF (A5, RTL) and saves/downloads it.
Future<void> saveReceiptPdf(ReceiptData r) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
  pw.Widget row(String k, String v) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(v, style: pw.TextStyle(font: font, fontSize: 11)),
            pw.Text(k,
                style: pw.TextStyle(
                    font: font, fontSize: 11, fontWeight: pw.FontWeight.bold)),
          ]));
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    textDirection: pw.TextDirection.rtl,
    margin: const pw.EdgeInsets.all(20),
    build: (c) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Center(
          child: pw.Text('إيصال سحب مواد',
              style: pw.TextStyle(font: font, fontSize: 18, fontWeight: pw.FontWeight.bold))),
      pw.SizedBox(height: 4),
      pw.Center(
          child: pw.Text('مستودع الشركة - Fast Buildings',
              style: pw.TextStyle(font: font, fontSize: 10, color: PdfColors.grey700))),
      pw.Divider(height: 16),
      row('رقم الإيصال', r.receiptId),
      row('التاريخ', '${r.ts.year}/${r.ts.month.toString().padLeft(2, '0')}/${r.ts.day.toString().padLeft(2, '0')}  ${r.ts.hour.toString().padLeft(2, '0')}:${r.ts.minute.toString().padLeft(2, '0')}'),
      row('المشروع', r.project),
      row('المستخدم', r.byName),
      if (r.note.isNotEmpty) row('ملاحظة', r.note),
      pw.SizedBox(height: 10),
      pw.TableHelper.fromTextArray(
        headers: ['الصنف', 'الوحدة', 'الكمية'],
        data: [for (final l in r.lines) [l.name, l.unit, '${l.qty}']],
        headerStyle: pw.TextStyle(font: font, fontSize: 10),
        cellStyle: pw.TextStyle(font: font, fontSize: 10),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
        cellAlignment: pw.Alignment.centerRight,
      ),
      pw.SizedBox(height: 8),
      pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.Text('إجمالي الأصناف: ${r.lines.length}',
              style: pw.TextStyle(font: font, fontSize: 11, fontWeight: pw.FontWeight.bold))),
      pw.Spacer(),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceAround, children: [
        pw.Text('توقيع المستلم: ....................', style: pw.TextStyle(font: font, fontSize: 10)),
        pw.Text('توقيع أمين المستودع: ....................', style: pw.TextStyle(font: font, fontSize: 10)),
      ]),
    ]),
  ));
  final Uint8List bytes = await doc.save();
  await FileSaver.instance.saveFile(
      name: 'receipt_${r.receiptId}',
      bytes: bytes,
      fileExtension: 'pdf',
      mimeType: MimeType.pdf);
}

/// QR payload printed on item stickers.
String itemQrCode(String itemId) => 'wh:item:$itemId';

/// Extracts an item id from a scanned/typed code (accepts raw ids too).
String? parseItemCode(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  if (t.startsWith('wh:item:')) return t.substring(8);
  if (RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(t)) return t;
  return null;
}
