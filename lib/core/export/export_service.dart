import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// A simple table for export: a title, headers and rows of strings.
class ExportTable {
  const ExportTable(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

/// Builds .xlsx / .pdf files from [ExportTable]s and saves/downloads them
/// (browser download on web, file save on Android).
class ExportService {
  static Uint8List buildExcel(List<ExportTable> tables) {
    final ex = Excel.createExcel();
    final first = ex.getDefaultSheet();
    for (var i = 0; i < tables.length; i++) {
      final t = tables[i];
      final name = t.title.length > 28 ? t.title.substring(0, 28) : t.title;
      final sheet = ex[name];
      sheet.isRTL = true;
      sheet.appendRow(t.headers.map((h) => TextCellValue(h)).toList());
      for (final r in t.rows) {
        sheet.appendRow(r.map<CellValue>((c) {
          final n = num.tryParse(c);
          return n == null
              ? TextCellValue(c)
              : (n is int ? IntCellValue(n) : DoubleCellValue(n.toDouble()));
        }).toList());
      }
    }
    if (first != null && tables.isNotEmpty) ex.delete(first);
    return Uint8List.fromList(ex.encode() ?? <int>[]);
  }

  static Future<Uint8List> buildPdf(String docTitle, List<ExportTable> tables) async {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo.ttf'));
    final theme = pw.ThemeData.withFont(base: font, bold: font);
    final doc = pw.Document(theme: theme);
    for (final t in tables) {
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(24),
        header: (c) => pw.Text('$docTitle - ${t.title}',
            style: pw.TextStyle(fontSize: 14, font: font)),
        build: (c) => [
          pw.TableHelper.fromTextArray(
            headers: t.headers,
            data: t.rows,
            cellStyle: pw.TextStyle(fontSize: 9, font: font),
            headerStyle: pw.TextStyle(fontSize: 10, font: font),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellAlignment: pw.Alignment.centerRight,
          ),
        ],
      ));
    }
    return doc.save();
  }

  static Future<void> saveExcel(String name, List<ExportTable> tables) =>
      FileSaver.instance.saveFile(
          name: name,
          bytes: buildExcel(tables),
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel);

  static Future<void> savePdf(
      String name, String title, List<ExportTable> tables) async {
    await FileSaver.instance.saveFile(
        name: name,
        bytes: await buildPdf(title, tables),
        fileExtension: 'pdf',
        mimeType: MimeType.pdf);
  }
}
