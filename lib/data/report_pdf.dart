/// The month as a PDF: three pages, the same figures the app draws.
///
/// Every number comes from the model's own getters, so the report and the
/// screens cannot disagree. The Arabic edition mirrors the whole page - the
/// logo, the cards, the bars and the table columns swap sides - because a page
/// that keeps an English skeleton under Arabic words reads as a translation
/// rather than as the app.
library;

import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'format.dart';
import 'models.dart';

/// Navy, the app's own ink, and the accent the screens use for money.
const PdfColor _navy = PdfColor.fromInt(0xFF1F2740);
const PdfColor _accent = PdfColor.fromInt(0xFF3D5BD9);
const PdfColor _ink2 = PdfColor.fromInt(0xFF5B6376);
const PdfColor _ink3 = PdfColor.fromInt(0xFF8A90A0);
const PdfColor _ring = PdfColor.fromInt(0xFFE4E7EE);
const PdfColor _green = PdfColor.fromInt(0xFF1F8A5B);
const PdfColor _red = PdfColor.fromInt(0xFFC0392B);

class _Fonts {
  _Fonts({
    required this.latin,
    required this.latinBold,
    required this.arabic,
    required this.arabicBold,
  });

  final pw.Font latin;
  final pw.Font latinBold;
  final pw.Font arabic;
  final pw.Font arabicBold;

  pw.Font of(bool ar, {bool bold = false}) =>
      ar ? (bold ? arabicBold : arabic) : (bold ? latinBold : latin);
}

Future<_Fonts> _loadFonts() async {
  final pw.Font latin = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'),
  );
  final pw.Font latinBold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'),
  );
  final pw.Font arabic = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
  );
  final pw.Font arabicBold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'),
  );
  return _Fonts(
    latin: latin,
    latinBold: latinBold,
    arabic: arabic,
    arabicBold: arabicBold,
  );
}

/// The report as bytes, ready to be saved as .pdf.
Future<Uint8List> reportPdf(MoneyData d, {bool ar = false}) async {
  final _Fonts f = await _loadFonts();
  final pw.MemoryImage logo = pw.MemoryImage(
    (await rootBundle.load('assets/brand/app_icon.png')).buffer.asUint8List(),
  );
  final pw.Document doc = pw.Document(
    title: ar ? 'تقرير ${d.month}' : 'Report ${d.month}',
    author: 'Moneyday',
  );

  final List<Entry> entries = List<Entry>.of(d.monthEntries)
    ..sort((Entry a, Entry b) => a.date.compareTo(b.date));
  final int perPage = 22;
  final int firstChunk = entries.length <= perPage ? entries.length : 14;
  final List<Entry> pageOne = entries.take(firstChunk).toList();
  final List<Entry> rest = entries.skip(firstChunk).toList();

  const PdfPageFormat a4 = PdfPageFormat.a4;
  const double margin = 44;

  pw.Widget header() => pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: <pw.Widget>[
      pw.Row(
        children: <pw.Widget>[
          pw.Container(width: 26, height: 26, child: pw.Image(logo)),
          pw.SizedBox(width: 9),
          pw.Text(
            'Moneyday',
            style: pw.TextStyle(
              font: f.of(ar, bold: true),
              fontFallback: <pw.Font>[f.of(!ar, bold: true)],
              fontSize: 15,
              color: _navy,
            ),
          ),
        ],
      ),
      pw.Text(
        ar ? 'تقرير شهري' : 'Monthly report',
        style: pw.TextStyle(
          font: f.of(ar),
          fontFallback: <pw.Font>[f.of(!ar)],
          fontSize: 10,
          color: _ink3,
        ),
      ),
    ],
  );

  pw.Widget titleBlock() => pw.Column(
    crossAxisAlignment: ar
        ? pw.CrossAxisAlignment.end
        : pw.CrossAxisAlignment.start,
    children: <pw.Widget>[
      pw.SizedBox(height: 18),
      pw.Text(
        d.month,
        style: pw.TextStyle(
          font: f.of(ar, bold: true),
          fontFallback: <pw.Font>[f.of(!ar, bold: true)],
          fontSize: 28,
          color: _navy,
        ),
      ),
      pw.SizedBox(height: 6),
      // The name is its own run, in its own direction and its own face. An
      // Arabic name inside an English line was being drawn letter by letter
      // the wrong way round, because a run only gets shaped when the text it
      // sits in is in its direction.
      pw.Row(
        mainAxisAlignment: ar
            ? pw.MainAxisAlignment.end
            : pw.MainAxisAlignment.start,
        children: <pw.Widget>[
          if (_displayName(d, ar).isNotEmpty) ...<pw.Widget>[
            pw.Text(
              _displayName(d, ar),
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(
                font: f.arabic,
                fontFallback: <pw.Font>[f.latin],
                fontSize: 10.5,
                color: _ink2,
              ),
            ),
            pw.Text(
              ' · ',
              style: pw.TextStyle(font: f.of(ar), fontSize: 10.5, color: _ink2),
            ),
          ],
          pw.Text(
            ar
                ? '${entries.length} حركة · ${currencyLabel(d.moneyCurrency, true)}'
                : '${entries.length} entries · ${currencyLabel(d.moneyCurrency, false)}',
            style: pw.TextStyle(
              font: f.of(ar),
              fontFallback: <pw.Font>[f.of(!ar)],
              fontSize: 10.5,
              color: _ink2,
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 14),
      pw.Container(height: 1, color: _ring),
    ],
  );

  pw.Widget card(String label, String value, String sub, PdfColor color) =>
      pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.symmetric(horizontal: 4),
          padding: const pw.EdgeInsets.fromLTRB(12, 11, 12, 11),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _ring),
            borderRadius: pw.BorderRadius.circular(9),
          ),
          child: pw.Column(
            crossAxisAlignment: ar
                ? pw.CrossAxisAlignment.end
                : pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                label.toUpperCase(),
                style: pw.TextStyle(
                  font: f.of(ar),
                  fontFallback: <pw.Font>[f.of(!ar)],
                  fontSize: 7.5,
                  color: _ink3,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                value,
                style: pw.TextStyle(
                  font: f.of(ar, bold: true),
                  fontFallback: <pw.Font>[f.of(!ar, bold: true)],
                  fontSize: 17,
                  color: color,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                sub,
                style: pw.TextStyle(
                  font: f.of(ar),
                  fontFallback: <pw.Font>[f.of(!ar)],
                  fontSize: 8,
                  color: _ink2,
                ),
              ),
            ],
          ),
        ),
      );

  pw.Widget bars() {
    final List<MapEntry<String, double>> rows = d.ringRows(
      ar: ar,
      otherLabel: ar ? 'غير ذلك' : 'Other',
      max: 6,
    );
    final double top = rows.isEmpty ? 1 : rows.first.value;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.SizedBox(height: 22),
        pw.Text(
          ar ? 'وين راحت الفلوس' : 'Where it went',
          style: pw.TextStyle(
            font: f.of(ar, bold: true),
            fontFallback: <pw.Font>[f.of(!ar, bold: true)],
            fontSize: 9,
            color: _ink3,
          ),
        ),
        pw.SizedBox(height: 8),
        for (final MapEntry<String, double> r in rows)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 7),
            child: pw.Row(
              children: <pw.Widget>[
                pw.SizedBox(
                  width: 92,
                  child: pw.Text(
                    _cat(d, r.key, ar),
                    textAlign: ar ? pw.TextAlign.right : pw.TextAlign.left,
                    style: pw.TextStyle(
                      font: f.of(ar),
                      fontFallback: <pw.Font>[f.of(!ar)],
                      fontSize: 9.5,
                      color: _navy,
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    height: 7,
                    decoration: pw.BoxDecoration(
                      color: const PdfColor.fromInt(0xFFEEF0F5),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: ar
                          ? pw.MainAxisAlignment.end
                          : pw.MainAxisAlignment.start,
                      children: <pw.Widget>[
                        pw.Expanded(
                          flex: top <= 0
                              ? 1
                              : (r.value / top * 100).clamp(1, 100).round(),
                          child: pw.Container(
                            decoration: pw.BoxDecoration(
                              color: _accent,
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: top <= 0
                              ? 99
                              : (100 - (r.value / top * 100).clamp(1, 100))
                                    .round(),
                          child: pw.SizedBox(),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.SizedBox(
                  width: 70,
                  child: pw.Text(
                    _money(r.value),
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(
                      font: f.of(ar),
                      fontFallback: <pw.Font>[f.of(!ar)],
                      fontSize: 9.5,
                      color: _navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  pw.Widget table(List<Entry> rows, {required bool withHead}) {
    final List<pw.Widget> cells = <pw.Widget>[];
    if (withHead) {
      cells.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(
            children: <pw.Widget>[
              _th(f, ar, ar ? 'التاريخ' : 'Date', width: 58),
              _th(f, ar, ar ? 'التصنيف' : 'Category', flex: 3),
              _th(f, ar, ar ? 'الحساب' : 'Account', flex: 3),
              _th(f, ar, ar ? 'المبلغ' : 'Amount', width: 78, end: true),
            ],
          ),
        ),
      );
      cells.add(pw.Container(height: 1, color: _ring));
    }
    for (final Entry e in rows) {
      final double signed = e.type == 'in'
          ? e.amount
          : (e.isTransfer ? 0 : -e.amount);
      cells.add(
        pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _ring, width: 0.5)),
          ),
          padding: const pw.EdgeInsets.symmetric(vertical: 5),
          child: pw.Row(
            children: <pw.Widget>[
              _td(f, ar, e.date, width: 58),
              _td(
                f,
                ar,
                e.isTransfer
                    ? (ar ? 'تحويل' : 'Transfer')
                    : _cat(d, e.categoryId, ar),
                flex: 3,
              ),
              _td(
                f,
                ar,
                e.isTransfer
                    ? '${_acct(d, e.accountId)} → ${_acct(d, e.toAccountId)}'
                    : _acct(d, e.accountId),
                flex: 3,
              ),
              _td(
                f,
                ar,
                _money(signed),
                width: 78,
                end: true,
                color: signed < 0 ? _red : (signed > 0 ? _green : _navy),
              ),
            ],
          ),
        ),
      );
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: cells,
    );
  }

  pw.Widget footer(pw.Context ctx) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 10),
    padding: const pw.EdgeInsets.only(top: 8),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _ring, width: 0.5)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(
          'Moneyday · ${d.month}',
          style: pw.TextStyle(
            font: f.of(ar),
            fontFallback: <pw.Font>[f.of(!ar)],
            fontSize: 8,
            color: _ink3,
          ),
        ),
        pw.Text(
          ar
              ? 'صفحة ${ctx.pageNumber} من ${ctx.pagesCount}'
              : 'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          style: pw.TextStyle(
            font: f.of(ar),
            fontFallback: <pw.Font>[f.of(!ar)],
            fontSize: 8,
            color: _ink3,
          ),
        ),
      ],
    ),
  );

  final double income = d.income;
  final double spent = d.spent;
  final double left = income - spent;
  final int daysLeft = d.daysLeft;
  final double perDay = daysLeft <= 0 ? left : left / daysLeft;

  doc.addPage(
    pw.Page(
      pageFormat: a4,
      margin: const pw.EdgeInsets.fromLTRB(margin, margin, margin, margin - 6),
      textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      build: (pw.Context ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: <pw.Widget>[
          header(),
          titleBlock(),
          pw.SizedBox(height: 16),
          pw.Row(
            children: <pw.Widget>[
              card(
                ar ? 'الداخل' : 'Income',
                _money(income),
                ar ? 'كل الداخل في الفترة' : 'all income this period',
                _green,
              ),
              card(
                ar ? 'المصروف' : 'Spending',
                _money(spent),
                ar ? '${entries.length} حركة' : '${entries.length} entries',
                _red,
              ),
              card(
                ar ? 'الفاضل' : 'Left',
                _money(left),
                ar ? '${_money(perDay)} في اليوم' : '${_money(perDay)} a day',
                _navy,
              ),
            ],
          ),
          bars(),
          pw.SizedBox(height: 20),
          pw.Text(
            ar ? 'الحركات' : 'The month',
            style: pw.TextStyle(
              font: f.of(ar, bold: true),
              fontFallback: <pw.Font>[f.of(!ar, bold: true)],
              fontSize: 9,
              color: _ink3,
            ),
          ),
          pw.SizedBox(height: 8),
          table(pageOne, withHead: true),
          pw.Spacer(),
          footer(ctx),
        ],
      ),
    ),
  );

  // Page two: the rest of the entries, then the accounts and the budgets.
  doc.addPage(
    pw.Page(
      pageFormat: a4,
      margin: const pw.EdgeInsets.fromLTRB(margin, margin, margin, margin - 6),
      textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      build: (pw.Context ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: <pw.Widget>[
          header(),
          pw.SizedBox(height: 16),
          pw.Text(
            ar ? 'باقي الحركات' : 'The rest of the month',
            style: pw.TextStyle(
              font: f.of(ar, bold: true),
              fontFallback: <pw.Font>[f.of(!ar, bold: true)],
              fontSize: 9,
              color: _ink3,
            ),
          ),
          pw.SizedBox(height: 8),
          table(rest, withHead: true),
          pw.SizedBox(height: 20),
          pw.Text(
            ar ? 'الحسابات' : 'Accounts',
            style: pw.TextStyle(
              font: f.of(ar, bold: true),
              fontFallback: <pw.Font>[f.of(!ar, bold: true)],
              fontSize: 9,
              color: _ink3,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: <pw.Widget>[
              _th(f, ar, ar ? 'الحساب' : 'Account', flex: 3),
              _th(f, ar, ar ? 'النوع' : 'Kind', flex: 2),
              _th(f, ar, ar ? 'العملة' : 'Currency', width: 52),
              _th(f, ar, ar ? 'الرصيد' : 'Balance', width: 80, end: true),
              _th(
                f,
                ar,
                ar ? 'حد الكريدت' : 'Credit limit',
                width: 80,
                end: true,
              ),
            ],
          ),
          pw.Container(height: 1, color: _ring),
          for (final Account a in d.accounts)
            pw.Container(
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: _ring, width: 0.5),
                ),
              ),
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              child: pw.Row(
                children: <pw.Widget>[
                  _td(f, ar, a.name, flex: 3),
                  _td(f, ar, _kind(a.kind, ar), flex: 2),
                  _td(
                    f,
                    ar,
                    currencyLabel(d.currencyOfAccount(a.id), ar),
                    width: 52,
                  ),
                  // A card has no balance to show: its figure is the limit, and the
                  // debt lives on the account's own page. The two columns stay
                  // separate so nothing is read as the other.
                  _td(
                    f,
                    ar,
                    a.kind == 'card' ? '—' : _money(d.balanceOfAccount(a) ?? 0),
                    width: 80,
                    end: true,
                  ),
                  _td(
                    f,
                    ar,
                    a.kind == 'card' ? _money(a.limit) : '—',
                    width: 80,
                    end: true,
                  ),
                ],
              ),
            ),
          pw.Spacer(),
          footer(ctx),
        ],
      ),
    ),
  );

  // Page three: the categories with their shares, and what could not be counted.
  doc.addPage(
    pw.Page(
      pageFormat: a4,
      margin: const pw.EdgeInsets.fromLTRB(margin, margin, margin, margin - 6),
      textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      build: (pw.Context ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: <pw.Widget>[
          header(),
          pw.SizedBox(height: 16),
          pw.Text(
            ar ? 'التصنيفات' : 'Categories',
            style: pw.TextStyle(
              font: f.of(ar, bold: true),
              fontFallback: <pw.Font>[f.of(!ar, bold: true)],
              fontSize: 9,
              color: _ink3,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: <pw.Widget>[
              _th(f, ar, ar ? 'التصنيف' : 'Category', flex: 4),
              _th(f, ar, ar ? 'النسبة' : 'Share', width: 70),
              _th(f, ar, ar ? 'المبلغ' : 'Amount', width: 90, end: true),
            ],
          ),
          pw.Container(height: 1, color: _ring),
          for (final MapEntry<String, double> r in d.ringRows(
            ar: ar,
            otherLabel: ar ? 'غير ذلك' : 'Other',
            max: 99,
          ))
            pw.Container(
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: _ring, width: 0.5),
                ),
              ),
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              child: pw.Row(
                children: <pw.Widget>[
                  _td(f, ar, _cat(d, r.key, ar), flex: 4),
                  _td(
                    f,
                    ar,
                    spent <= 0 ? '—' : '${(r.value / spent * 100).round()}%',
                    width: 70,
                  ),
                  _td(f, ar, _money(r.value), width: 90, end: true),
                ],
              ),
            ),
          pw.SizedBox(height: 18),
          _notes(d, ar, f),
          pw.Spacer(),
          footer(ctx),
        ],
      ),
    ),
  );

  return doc.save();
}

pw.Widget _notes(MoneyData d, bool ar, _Fonts f) {
  final List<String> notes = <String>[];
  final Set<String> currencies = <String>{
    for (final Account a in d.accounts) d.currencyOfAccount(a.id),
  };
  if (currencies.length > 1) {
    notes.add(
      ar
          ? 'فيه أكتر من عملة، وكل عملة بأرقامها لوحدها. مفيش تحويل بينهم في التقرير.'
          : 'More than one currency, and each keeps its own figures. Nothing is converted in this report.',
    );
  }
  final List<String> short = <String>[
    for (final Account a in d.accounts)
      if (a.kind != 'card' && (d.balanceOfAccount(a) ?? 0) < -0.004) a.name,
  ];
  if (short.isNotEmpty) {
    notes.add(
      ar
          ? 'حسابات ناقصة: ${short.join(' · ')}. غالباً فيه حركة قديمة مش متسجلة.'
          : 'Accounts below zero: ${short.join(' · ')}. A movement before this is probably missing.',
    );
  }
  if (notes.isEmpty) {
    notes.add(
      ar ? 'كل الأرقام دي من نفس حساب التطبيق، ومفيش رقم محسوب مرتين.' : 'Every figure here comes from the same arithmetic the app uses, and nothing is counted twice.',
    );
  }
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: <pw.Widget>[
      for (final String n in notes)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Text(
            n,
            style: pw.TextStyle(
              font: f.of(ar),
              fontFallback: <pw.Font>[f.of(!ar)],
              fontSize: 8.5,
              color: _ink3,
            ),
          ),
        ),
    ],
  );
}

pw.Widget _th(
  _Fonts f,
  bool ar,
  String text, {
  double width = 0,
  int flex = 0,
  bool end = false,
}) {
  final pw.Widget t = pw.Text(
    text,
    textAlign: end
        ? pw.TextAlign.right
        : (ar ? pw.TextAlign.right : pw.TextAlign.left),
    style: pw.TextStyle(
      font: f.of(ar, bold: true),
      fontFallback: <pw.Font>[f.of(!ar, bold: true)],
      fontSize: 7.5,
      color: _ink3,
    ),
  );
  if (width > 0) return pw.SizedBox(width: width, child: t);
  return pw.Expanded(flex: flex == 0 ? 1 : flex, child: t);
}

pw.Widget _td(
  _Fonts f,
  bool ar,
  String text, {
  double width = 0,
  int flex = 0,
  bool end = false,
  PdfColor color = _navy,
}) {
  final pw.Widget t = pw.Text(
    text,
    textAlign: end
        ? pw.TextAlign.right
        : (ar ? pw.TextAlign.right : pw.TextAlign.left),
    style: pw.TextStyle(
      font: f.of(ar),
      fontFallback: <pw.Font>[f.of(!ar)],
      fontSize: 9,
      color: color,
    ),
  );
  if (width > 0) return pw.SizedBox(width: width, child: t);
  return pw.Expanded(flex: flex == 0 ? 1 : flex, child: t);
}

/// Money with its thousands separated, because a report is read at a glance and
/// 12506.00 is not.
String _money(double v) {
  final bool neg = v < 0;
  final String fixed = v.abs().toStringAsFixed(2);
  final List<String> parts = fixed.split('.');
  final String whole = parts[0];
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
    out.write(whole[i]);
  }
  return '${neg ? '-' : ''}$out.${parts[1]}';
}

/// His name in the language of the page, and the other one when that is empty.
/// Never blank while either exists, and never an Arabic run inside an English
/// line when an English name was given.
String _displayName(MoneyData d, bool ar) {
  final String want = ar ? d.settings.name : d.settings.nameEn;
  final String other = ar ? d.settings.nameEn : d.settings.name;
  return want.trim().isNotEmpty ? want.trim() : other.trim();
}

String _acct(MoneyData d, String id) {
  for (final Account a in d.accounts) {
    if (a.id == id) return a.name;
  }
  return '';
}

String _cat(MoneyData d, String id, bool ar) {
  for (final Category c in d.categories) {
    if (c.id == id) return ar && c.ar.isNotEmpty ? c.ar : c.en;
  }
  return id;
}

String _kind(String kind, bool ar) {
  switch (kind) {
    case 'card':
      return ar ? 'كريدت كارد' : 'Credit card';
    case 'bank':
      return ar ? 'بنك' : 'Bank';
    case 'wallet':
      return ar ? 'محفظة' : 'Wallet';
    default:
      return ar ? 'كاش' : 'Cash';
  }
}
