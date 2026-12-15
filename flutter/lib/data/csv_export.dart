import 'models.dart';

// Saving the file is the only platform-shaped part: the browser hands it to a
// download, and a phone has no such thing, so the implementation is chosen at
// compile time and the screen asks whether it exists.
export 'csv_save_native.dart' if (dart.library.html) 'csv_save_web.dart';

/// The CSV the app exports: one row per entry, English column names so the
/// file opens straight in a spreadsheet.
String buildCsv(MoneyData d) {
  final StringBuffer out = StringBuffer('Date,Time,Type,Amount,Category,Account,Merchant,Note,Tags\n');
  final List<Entry> rows = List<Entry>.of(d.entries)
    ..sort((Entry a, Entry b) => '${a.date} ${a.time}'.compareTo('${b.date} ${b.time}'));
  for (final Entry e in rows) {
    final String cat = d.categories.where((Category c) => c.id == e.categoryId).map((Category c) => c.name(false)).join();
    final String acc = d.accounts.where((Account a) => a.id == e.accountId).map((Account a) => a.name).join();
    final String type = e.type == 'in' ? 'Income' : (e.type == 'xfer' ? 'Transfer' : 'Expense');
    // Every field is quoted, not only the ones that need it, so a merchant or
    // a note with a comma or a quote cannot break the row on the way back in.
    out.writeln(<String>[
      _q(e.date),
      _q(e.time),
      _q(type),
      _q(e.amount.toStringAsFixed(2)),
      _q(cat),
      _q(acc),
      _q(e.merchant),
      _q(e.description),
      _q(e.tags.join(' ')),
    ].join(','));
  }
  return out.toString();
}

String _q(String s) => '"${s.replaceAll('"', '""')}"';

/// The name says what is inside: the range the file covers, or the day it was
/// exported when there is nothing to cover.
String csvFilename(MoneyData d, DateTime now) {
  final List<Entry> rows = List<Entry>.of(d.entries)..sort((Entry a, Entry b) => a.date.compareTo(b.date));
  if (rows.isEmpty) {
    return 'moneyday-export-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.csv';
  }
  return 'moneyday-${rows.first.date}_to-${rows.last.date}.csv';
}
