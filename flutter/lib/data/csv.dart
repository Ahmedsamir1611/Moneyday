/// The web app's CSV, both ways.
///
/// The format is not invented here: it is the one the live web app writes and
/// reads, taken from its own bundle. Its export builds this header
///
///   date,type,category,account,to_account,amount_egp,note,merchant,time,tags
///
/// with the type worded income / expense / transfer, the amount in pounds to
/// two decimals, categories and accounts by name, and a value quoted only when
/// it contains a quote, a comma or a newline. Its import reads a header by name
/// (with aliases, English and Arabic), or falls back to positional columns when
/// fewer than three names are recognised. Matching both exactly is what makes a
/// file go across and come back.
library;

import 'models.dart';

/// One row of an imported file, and what the app made of it.
class CsvRow {
  CsvRow({
    required this.line,
    required this.date,
    required this.type,
    required this.amount,
    required this.categoryName,
    required this.accountName,
    required this.toName,
    required this.note,
    required this.merchant,
    required this.time,
    required this.tags,
    this.status = 'ok',
    this.message = '',
  });

  final int line;
  final String date; // yyyy-MM-dd
  final String type; // in | out | xfer
  final double amount;
  final String categoryName;
  final String accountName;
  final String toName;
  final String note;
  final String merchant;
  final String time;
  final List<String> tags;

  /// ok, dup, or error.
  final String status;
  final String message;

  bool get ok => status == 'ok';
  bool get dup => status == 'dup';
  bool get error => status == 'error';
}

class CsvScan {
  CsvScan({
    required this.rows,
    required this.newAccounts,
    required this.unknownCategories,
    this.fatal = '',
  });

  final List<CsvRow> rows;
  final List<String> newAccounts;
  final List<String> unknownCategories;

  /// empty, header or empty - the reason the whole file could not be read.
  final String fatal;

  int get total => rows.length;
  int get ok => rows.where((CsvRow r) => r.ok).length;
  int get dup => rows.where((CsvRow r) => r.dup).length;
  int get errors => rows.where((CsvRow r) => r.error).length;
}

/// The ledger as the web app's CSV.
String csvFor(MoneyData d) {
  final List<String> out = <String>['date,type,category,account,to_account,amount_egp,note,merchant,time,tags'];
  final List<Entry> rows = List<Entry>.of(d.entries)
    ..sort((Entry a, Entry b) => a.date == b.date ? a.id.compareTo(b.id) : a.date.compareTo(b.date));
  for (final Entry e in rows) {
    final bool xfer = e.type == 'xfer';
    final String type = e.type == 'in' ? 'income' : (xfer ? 'transfer' : 'expense');
    final String category = xfer ? '' : _q(d.categoryOf(e.categoryId)?.en ?? '');
    final String account = _q(d.accountOf(e.accountId)?.name ?? '');
    final String to = xfer ? _q(d.accountOf(e.toAccountId)?.name ?? '') : '';
    out.add(<String>[
      e.date,
      type,
      category,
      account,
      to,
      e.amount.toStringAsFixed(2),
      _q(e.description),
      _q(e.merchant),
      e.time,
      _q(e.tags.join('|')),
    ].join(','));
  }
  return out.join('\n');
}

/// A value quoted only when it has to be, the way the web app writes it.
String _q(String v) {
  if (v.contains('"') || v.contains(',') || v.contains('\n')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

/// Splits one CSV line into cells, honouring quoted cells with "" escapes.
List<String> splitCsvLine(String line) {
  final List<String> out = <String>[];
  final StringBuffer cell = StringBuffer();
  bool quoted = false;
  for (int i = 0; i < line.length; i++) {
    final String ch = line[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == ',') {
      out.add(cell.toString());
      cell.clear();
    } else {
      cell.write(ch);
    }
  }
  out.add(cell.toString());
  return out;
}

/// The header names the web app accepts, in its own words.
const Map<String, String> _kAliases = <String, String>{
  'date': 'date',
  'day': 'date',
  'type': 'type',
  'kind': 'type',
  'category': 'category',
  'cat': 'category',
  'account': 'account',
  'from_account': 'account',
  'to_account': 'to',
  'toaccount': 'to',
  'destination': 'to',
  'amount_egp': 'amount',
  'amount': 'amount',
  'value': 'amount',
  'egp': 'amount',
  'note': 'note',
  'notes': 'note',
  'description': 'note',
  'memo': 'note',
  'merchant': 'merchant',
  'store': 'merchant',
  'time': 'time',
  'tags': 'tags',
  // The Arabic column names the web app also accepts, so a file he made in
  // Arabic Excel reads the same as one the app wrote.
  'التاريخ': 'date',
  'النوع': 'type',
  'الفئة': 'category',
  'التصنيف': 'category',
  'الحساب': 'account',
  'المبلغ': 'amount',
  'ملاحظة': 'note',
  'ملاحظات': 'note',
  'التاجر': 'merchant',
  'الوقت': 'time',
  'الوسوم': 'tags',
};

/// Reads a file the web app wrote, without writing anything: what it found, and
/// which rows are already here.
CsvScan scanCsv(String text, MoneyData d) {
  // A file saved by a spreadsheet may start with a byte-order mark; left in, it
  // becomes part of the first column's name and the header stops matching.
  final String clean = text.startsWith('\uFEFF') ? text.substring(1) : text;
  final List<String> lines = clean.replaceAll('\r\n', '\n').split('\n').where((String l) => l.trim().isNotEmpty).toList();
  if (lines.isEmpty) return CsvScan(rows: const <CsvRow>[], newAccounts: const <String>[], unknownCategories: const <String>[], fatal: 'empty');

  final List<String> head = splitCsvLine(lines.first);
  final List<String> fields = head
      .map((String h) => _kAliases[h.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_')] ?? '')
      .toList();
  final bool named = fields.where((String f) => f.isNotEmpty).length >= 3;
  final Map<String, int> at = <String, int>{};
  if (named) {
    for (int i = 0; i < fields.length; i++) {
      if (fields[i].isNotEmpty && !at.containsKey(fields[i])) at[fields[i]] = i;
    }
  } else {
    const List<String> order = <String>['date', 'type', 'category', 'account', 'to', 'amount', 'note'];
    for (int i = 0; i < order.length; i++) {
      at[order[i]] = i;
    }
  }
  if (!at.containsKey('date') || !at.containsKey('amount')) {
    return CsvScan(rows: const <CsvRow>[], newAccounts: const <String>[], unknownCategories: const <String>[], fatal: 'header');
  }

  final Set<String> accounts = <String>{for (final Account a in d.accounts) a.name.trim().toLowerCase()};
  final Set<String> known = <String>{};
  final List<String> newAccounts = <String>[];
  final List<String> unknownCats = <String>[];
  final Set<String> already = <String>{for (final Entry e in d.entries) _keyOf(e)};
  final List<CsvRow> rows = <CsvRow>[];

  for (int i = named ? 1 : 0; i < lines.length; i++) {
    final List<String> c = splitCsvLine(lines[i]);
    String cell(String f) {
      final int? k = at[f];
      if (k == null || k >= c.length) return '';
      return c[k].trim();
    }

    final String date = _dateOf(cell('date'));
    if (date.isEmpty) {
      rows.add(CsvRow(line: i + 1, date: '', type: 'out', amount: 0, categoryName: '', accountName: '', toName: '', note: '', merchant: '', time: '', tags: const <String>[], status: 'error', message: 'date'));
      continue;
    }
    final String type = _typeOf(cell('type'));
    final double amount = _amountOf(cell('amount'));
    if (amount <= 0) {
      rows.add(CsvRow(line: i + 1, date: date, type: type, amount: 0, categoryName: '', accountName: '', toName: '', note: '', merchant: '', time: '', tags: const <String>[], status: 'error', message: 'amount'));
      continue;
    }
    final String accountName = cell('account');
    final String toName = cell('to');
    final String categoryName = cell('category');
    final String note = cell('note');
    final List<String> tags = cell('tags').split('|').map((String t) => t.trim()).where((String t) => t.isNotEmpty).toList();
    final CsvRow row = CsvRow(
      line: i + 1,
      date: date,
      type: type,
      amount: amount,
      categoryName: categoryName,
      accountName: accountName,
      toName: toName,
      note: note,
      merchant: cell('merchant'),
      time: cell('time'),
      tags: tags,
    );
    final String key = <String>[
      row.date,
      row.type,
      (row.amount * 100).round().toString(),
      categoryIdFor(categoryName, d) ?? 'other',
      accountIdFor(accountName, d) ?? 'new:${accountName.toLowerCase()}',
      row.type == 'xfer' ? (accountIdFor(toName, d) ?? 'new:${toName.toLowerCase()}') : '0',
      row.note.toLowerCase(),
    ].join('|');
    if (already.contains(key)) {
      rows.add(CsvRow(
        line: row.line, date: row.date, type: row.type, amount: row.amount, categoryName: row.categoryName,
        accountName: row.accountName, toName: row.toName, note: row.note, merchant: row.merchant,
        time: row.time, tags: row.tags, status: 'dup'));
      continue;
    }
    already.add(key);
    if (accountName.isNotEmpty && !accounts.contains(accountName.toLowerCase())) {
      accounts.add(accountName.toLowerCase());
      if (!newAccounts.contains(accountName)) newAccounts.add(accountName);
    }
    if (toName.isNotEmpty && !accounts.contains(toName.toLowerCase())) {
      accounts.add(toName.toLowerCase());
      if (!newAccounts.contains(toName)) newAccounts.add(toName);
    }
    if (row.type != 'xfer' && categoryName.isNotEmpty && categoryIdFor(categoryName, d) == null && !unknownCats.contains(categoryName)) {
      unknownCats.add(categoryName);
    }
    known.add(key);
    rows.add(row);
  }
  return CsvScan(rows: rows, newAccounts: newAccounts, unknownCategories: unknownCats);
}

String _keyOf(Entry e) => <String>[
      e.date,
      e.type,
      (e.amount * 100).round().toString(),
      e.categoryId.isEmpty ? 'other' : e.categoryId,
      e.accountId,
      e.type == 'xfer' ? e.toAccountId : '0',
      e.description.toLowerCase(),
    ].join('|');

String _dateOf(String v) {
  final String s = v.trim();
  final RegExpMatch? iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
  if (iso != null) {
    final int m = int.parse(iso.group(2)!);
    final int day = int.parse(iso.group(3)!);
    if (m < 1 || m > 12 || day < 1 || day > 31) return '';
    return '${iso.group(1)}-${m.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }
  final RegExpMatch? dmy = RegExp(r'^(\d{1,2})[/.](\d{1,2})[/.](\d{4})$').firstMatch(s);
  if (dmy != null) {
    final int day = int.parse(dmy.group(1)!);
    final int m = int.parse(dmy.group(2)!);
    if (m < 1 || m > 12 || day < 1 || day > 31) return '';
    return '${dmy.group(3)}-${m.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }
  return '';
}

String _typeOf(String v) {
  switch (v.trim().toLowerCase()) {
    case 'income':
    case 'in':
    case 'credit':
    case 'deposit':
    case 'دخل':
    case 'إيداع':
      return 'in';
    case 'transfer':
    case 'xfer':
    case 'move':
    case 'تحويل':
      return 'xfer';
    default:
      return 'out';
  }
}

double _amountOf(String v) {
  String s = v.replaceAll(' ', '').replaceAll('\u00a0', '');
  if (s.contains(',') && !s.contains('.')) {
    // "1,299" is a thousands separator; "12,50" is a decimal comma.
    final int after = s.length - s.lastIndexOf(',') - 1;
    s = after == 2 ? s.replaceAll(',', '.') : s.replaceAll(',', '');
  } else {
    s = s.replaceAll(',', '');
  }
  final double? n = double.tryParse(s);
  if (n == null || n <= 0) return 0;
  return n;
}

String? categoryIdFor(String name, MoneyData d) {
  final String want = name.trim().toLowerCase();
  if (want.isEmpty) return null;
  for (final Category c in d.categories) {
    if (c.en.toLowerCase() == want || c.ar.trim().toLowerCase() == want) return c.id;
  }
  return null;
}

String? accountIdFor(String name, MoneyData d) {
  final String want = name.trim().toLowerCase();
  if (want.isEmpty) return null;
  for (final Account a in d.accounts) {
    if (a.name.trim().toLowerCase() == want) return a.id;
  }
  return null;
}
