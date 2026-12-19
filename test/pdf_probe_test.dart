import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('probe: does the pdf package shape Arabic', () async {
    final pw.Font regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
    );
    final pw.Document doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      build: (pw.Context c) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text('تقرير ديسمبر 2026', style: pw.TextStyle(font: regular, fontSize: 26)),
          pw.SizedBox(height: 12),
          pw.Text('الإيجار 4,500.00 · سوبر ماركت 312.50', style: pw.TextStyle(font: regular, fontSize: 14)),
        ],
      ),
    ));
    await File('/tmp/arabic-probe.pdf').writeAsBytes(await doc.save());
  });
}
