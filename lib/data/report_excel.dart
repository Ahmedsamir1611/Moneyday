/// The month as a workbook.
///
/// Six sheets, in the order the mockup showed him: Transactions, Summary,
/// Accounts, Categories, Budgets, Bills. Every figure comes from the app's own
/// getters - the same arithmetic the screens draw - so the file and the app can
/// never disagree: there is no second implementation here, only a second place
/// to print the first one.
///
/// Written as a real .xlsx: a zip of the parts Excel expects, with inline
/// strings so there is no shared-string table to keep in step. A figure is a
/// number cell with a format, not text, so a total he selects in Excel adds up.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'models.dart';

/// One cell: text, a number, or a heading.
class _Cell {
  const _Cell.text(this.text, {this.head = false, this.bold = false})
    : number = null,
      money = false;
  const _Cell.number(this.number, {this.bold = false, this.money = true})
    : text = '',
      head = false;

  final String text;
  final double? number;
  final bool head;
  final bool bold;
  final bool money;
}

/// The workbook as bytes, ready to be saved as .xlsx.
Uint8List reportWorkbook(MoneyData d, {bool ar = false}) {
  final List<_Sheet> sheets = <_Sheet>[
    _transactions(d, ar),
    _summary(d, ar),
    _accounts(d, ar),
    _categories(d, ar),
    _budgets(d, ar),
    _bills(d, ar),
  ];
  return _zip(sheets);
}

class _Sheet {
  _Sheet(this.name, this.rows);
  final String name;
  final List<List<_Cell>> rows;
}

_Sheet _transactions(MoneyData d, bool ar) {
  final List<List<_Cell>> rows = <List<_Cell>>[
    <_Cell>[_Cell.text(_periodLine(d, ar), bold: true)],
    <_Cell>[_Cell.text(d.moneyCurrency)],
    <_Cell>[],
    <_Cell>[
      _Cell.text(ar ? 'التاريخ' : 'Date', head: true),
      _Cell.text(ar ? 'النوع' : 'Type', head: true),
      _Cell.text(ar ? 'التصنيف' : 'Category', head: true),
      _Cell.text(ar ? 'الحساب' : 'Account', head: true),
      _Cell.text(ar ? 'المبلغ' : 'Amount', head: true),
      _Cell.text(ar ? 'التاجر / ملاحظة' : 'Merchant / note', head: true),
    ],
  ];
  final List<Entry> list = List<Entry>.of(d.monthEntries)
    ..sort((Entry a, Entry b) => a.date.compareTo(b.date));
  double net = 0;
  for (final Entry e in list) {
    final double signed = e.type == 'in'
        ? e.amount
        : (e.isTransfer ? 0 : -e.amount);
    net += signed;
    rows.add(<_Cell>[
      _Cell.text(e.date),
      _Cell.text(_typeWord(e, ar)),
      _Cell.text(e.isTransfer ? '—' : _categoryName(d, e.categoryId, ar)),
      _Cell.text(
        e.isTransfer
            ? '${_accountName(d, e.accountId)} → ${_accountName(d, e.toAccountId)}'
            : _accountName(d, e.accountId),
      ),
      _Cell.number(signed),
      _Cell.text(
        <String>[
          e.merchant,
          e.description,
        ].where((String s) => s.trim().isNotEmpty).join(' · '),
      ),
    ]);
  }
  rows.add(<_Cell>[]);
  rows.add(<_Cell>[
    _Cell.text(ar ? 'الصافي للفترة' : 'Net for the period', bold: true),
    _Cell.number(net, bold: true),
  ]);
  return _Sheet(ar ? 'الحركات' : 'Transactions', rows);
}

_Sheet _summary(MoneyData d, bool ar) {
  final double income = d.income;
  final double spent = d.spent;
  final int days = d.daysLeft;
  return _Sheet(ar ? 'الملخص' : 'Summary', <List<_Cell>>[
    <_Cell>[_Cell.text(_periodLine(d, ar), bold: true)],
    <_Cell>[_Cell.text(d.moneyCurrency)],
    <_Cell>[],
    <_Cell>[
      _Cell.text(ar ? 'البند' : 'Item', head: true),
      _Cell.text(ar ? 'المبلغ' : 'Amount', head: true),
    ],
    <_Cell>[_Cell.text(ar ? 'الداخل' : 'Income'), _Cell.number(income)],
    <_Cell>[_Cell.text(ar ? 'المصروف' : 'Spending'), _Cell.number(spent)],
    <_Cell>[_Cell.text(ar ? 'الفاضل' : 'Left'), _Cell.number(income - spent)],
    <_Cell>[
      _Cell.text(ar ? 'على كام يوم' : 'Over how many days'),
      _Cell.number(days.toDouble(), money: false),
    ],
    <_Cell>[
      _Cell.text(ar ? 'في اليوم' : 'A day'),
      _Cell.number(days <= 0 ? 0 : (income - spent) / days),
    ],
  ]);
}

_Sheet _accounts(MoneyData d, bool ar) {
  final List<List<_Cell>> rows = <List<_Cell>>[
    <_Cell>[_Cell.text(_periodLine(d, ar), bold: true)],
    <_Cell>[],
    <_Cell>[
      _Cell.text(ar ? 'الحساب' : 'Account', head: true),
      _Cell.text(ar ? 'النوع' : 'Kind', head: true),
      _Cell.text(ar ? 'العملة' : 'Currency', head: true),
      _Cell.text(ar ? 'الرصيد الافتتاحي' : 'Opening', head: true),
      _Cell.text(ar ? 'الرصيد الحالي' : 'Balance now', head: true),
      _Cell.text(ar ? 'حد الكريدت' : 'Credit limit', head: true),
    ],
  ];
  for (final Account a in d.accounts) {
    final double? bal = d.balanceOfAccount(a);
    rows.add(<_Cell>[
      _Cell.text(a.name),
      _Cell.text(_kindWord(a.kind, ar)),
      _Cell.text(d.currencyOfAccount(a.id)),
      _Cell.number(a.opening),
      a.kind == 'card'
          ? _Cell.text(ar ? 'دين' : 'a debt')
          : _Cell.number(bal ?? 0),
      a.kind == 'card' ? _Cell.number(a.limit) : _Cell.text('—'),
    ]);
  }
  return _Sheet(ar ? 'الحسابات' : 'Accounts', rows);
}

_Sheet _categories(MoneyData d, bool ar) {
  final List<MapEntry<String, double>> rowsData = d.ringRows(
    ar: ar,
    otherLabel: ar ? 'غير ذلك' : 'Other',
    max: 99,
  );
  final List<List<_Cell>> rows = <List<_Cell>>[
    <_Cell>[_Cell.text(_periodLine(d, ar), bold: true)],
    <_Cell>[],
    <_Cell>[
      _Cell.text(ar ? 'التصنيف' : 'Category', head: true),
      _Cell.text(ar ? 'المبلغ' : 'Amount', head: true),
    ],
  ];
  for (final MapEntry<String, double> r in rowsData) {
    // ringRows hands back ids; the sheet prints the name he reads on screen.
    rows.add(<_Cell>[
      _Cell.text(_categoryName(d, r.key, ar)),
      _Cell.number(r.value),
    ]);
  }
  return _Sheet(ar ? 'التصنيفات' : 'Categories', rows);
}

_Sheet _budgets(MoneyData d, bool ar) {
  final List<List<_Cell>> rows = <List<_Cell>>[
    <_Cell>[_Cell.text(_periodLine(d, ar), bold: true)],
    <_Cell>[],
    <_Cell>[
      _Cell.text(ar ? 'الميزانية' : 'Budget', head: true),
      _Cell.text(ar ? 'المحدد' : 'Set', head: true),
      _Cell.text(ar ? 'المصروف' : 'Spent', head: true),
      _Cell.text(ar ? 'الفاضل' : 'Left', head: true),
    ],
  ];
  d.budgets.forEach((String id, double limit) {
    final double spent = d.spentUnder(id);
    rows.add(<_Cell>[
      _Cell.text(_categoryName(d, id, ar)),
      _Cell.number(limit),
      _Cell.number(spent),
      _Cell.number(limit - spent),
    ]);
  });
  return _Sheet(ar ? 'الميزانيات' : 'Budgets', rows);
}

_Sheet _bills(MoneyData d, bool ar) {
  final List<List<_Cell>> rows = <List<_Cell>>[
    <_Cell>[_Cell.text(_periodLine(d, ar), bold: true)],
    <_Cell>[],
    <_Cell>[
      _Cell.text(ar ? 'الفاتورة' : 'Bill', head: true),
      _Cell.text(ar ? 'المبلغ' : 'Amount', head: true),
      _Cell.text(ar ? 'يوم الاستحقاق' : 'Due day', head: true),
      _Cell.text(ar ? 'مدفوعة؟' : 'Paid?', head: true),
    ],
  ];
  for (final Bill b in d.bills) {
    final bool paid = b.paidMonths.contains(d.month);
    rows.add(<_Cell>[
      _Cell.text(b.name),
      _Cell.number(b.amount),
      _Cell.number(b.day.toDouble(), money: false),
      _Cell.text(paid ? (ar ? 'مدفوعة' : 'paid') : (ar ? 'لسه' : 'not yet')),
    ]);
  }
  return _Sheet(ar ? 'الفواتير' : 'Bills', rows);
}

String _periodLine(MoneyData d, bool ar) {
  final String month = d.month;
  return ar ? 'تقرير $month' : 'Report $month';
}

String _typeWord(Entry e, bool ar) {
  if (e.type == 'in') return ar ? 'داخل' : 'Income';
  if (e.isTransfer) return ar ? 'تحويل' : 'Transfer';
  return ar ? 'مصروف' : 'Expense';
}

String _kindWord(String kind, bool ar) {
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

String _accountName(MoneyData d, String id) {
  for (final Account a in d.accounts) {
    if (a.id == id) return a.name;
  }
  return '';
}

String _categoryName(MoneyData d, String id, bool ar) {
  for (final Category c in d.categories) {
    if (c.id == id) return ar && c.ar.isNotEmpty ? c.ar : c.en;
  }
  return id;
}

// ---------------------------------------------------------------- the zip

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _col(int i) {
  // 0 -> A, 25 -> Z, 26 -> AA
  String s = '';
  int n = i;
  while (true) {
    s = String.fromCharCode(65 + (n % 26)) + s;
    n = n ~/ 26 - 1;
    if (n < 0) break;
  }
  return s;
}

String _sheetXml(_Sheet sheet, {required bool ar}) {
  final StringBuffer b = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    )
    ..write('<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>')
    ..write(
      '<cols><col min="1" max="1" width="14" customWidth="1"/>'
      '<col min="2" max="2" width="14" customWidth="1"/>'
      '<col min="3" max="3" width="22" customWidth="1"/>'
      '<col min="4" max="4" width="22" customWidth="1"/>'
      '<col min="5" max="5" width="16" customWidth="1"/>'
      '<col min="6" max="6" width="40" customWidth="1"/></cols>',
    )
    ..write('<sheetData>');
  for (int r = 0; r < sheet.rows.length; r++) {
    final List<_Cell> row = sheet.rows[r];
    if (row.isEmpty) continue;
    b.write('<row r="${r + 1}">');
    for (int c = 0; c < row.length; c++) {
      final _Cell cell = row[c];
      final String ref = '${_col(c)}${r + 1}';
      if (cell.number != null) {
        b.write(
          '<c r="$ref" s="${cell.bold ? 3 : (cell.money ? 2 : 1)}">'
          '<v>${cell.number}</v></c>',
        );
      } else if (cell.text.isNotEmpty) {
        b.write(
          '<c r="$ref" s="${cell.head ? 4 : (cell.bold ? 5 : 0)}" t="inlineStr">'
          '<is><t xml:space="preserve">${_esc(cell.text)}</t></is></c>',
        );
      }
    }
    b.write('</row>');
  }
  b.write('</sheetData></worksheet>');
  return b.toString();
}

const String _styles =
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
<numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0.00"/></numFmts>
<fonts count="4">
<font><sz val="11"/><name val="Calibri"/></font>
<font><b/><sz val="11"/><name val="Calibri"/></font>
<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>
<font><b/><sz val="14"/><name val="Calibri"/></font>
</fonts>
<fills count="3">
<fill><patternFill patternType="none"/></fill>
<fill><patternFill patternType="gray125"/></fill>
<fill><patternFill patternType="solid"><fgColor rgb="FF1F2740"/><bgColor indexed="64"/></patternFill></fill>
</fills>
<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
<cellXfs count="6">
<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"><alignment horizontal="right"/></xf>
<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"><alignment horizontal="right"/></xf>
<xf numFmtId="164" fontId="1" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"><alignment horizontal="right"/></xf>
<xf numFmtId="0" fontId="2" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>
<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>
</cellXfs>
<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
</styleSheet>''';

Uint8List _zip(List<_Sheet> sheets) {
  final Archive a = Archive();
  void add(String path, String content) {
    final List<int> bytes = utf8.encode(content);
    a.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  final StringBuffer types = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
    )
    ..write(
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
    )
    ..write('<Default Extension="xml" ContentType="application/xml"/>')
    ..write(
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>',
    )
    ..write(
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>',
    );
  for (int i = 0; i < sheets.length; i++) {
    types.write(
      '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
    );
  }
  types.write('</Types>');
  add('[Content_Types].xml', types.toString());

  add(
    '_rels/.rels',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
  );

  final StringBuffer wb = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>',
    );
  for (int i = 0; i < sheets.length; i++) {
    wb.write(
      '<sheet name="${_esc(sheets[i].name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
    );
  }
  wb.write('</sheets></workbook>');
  add('xl/workbook.xml', wb.toString());

  final StringBuffer rels = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    );
  for (int i = 0; i < sheets.length; i++) {
    rels.write(
      '<Relationship Id="rId${i + 1}" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
      'Target="worksheets/sheet${i + 1}.xml"/>',
    );
  }
  rels.write(
    '<Relationship Id="rId${sheets.length + 1}" '
    'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>',
  );
  rels.write('</Relationships>');
  add('xl/_rels/workbook.xml.rels', rels.toString());

  add('xl/styles.xml', _styles);
  for (int i = 0; i < sheets.length; i++) {
    add('xl/worksheets/sheet${i + 1}.xml', _sheetXml(sheets[i], ar: false));
  }

  final List<int>? out = ZipEncoder().encode(a);
  return Uint8List.fromList(out ?? <int>[]);
}
