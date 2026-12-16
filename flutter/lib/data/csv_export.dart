import 'csv.dart';
import 'models.dart';

// Saving the file is the only platform-shaped part: the browser hands it to a
// download, and a phone has no such thing, so the implementation is chosen at
// compile time and the screen asks whether it exists.
export 'csv_save_native.dart' if (dart.library.html) 'csv_save_web.dart';

/// The ledger as the web app's CSV, so a file can go across and come back.
///
/// The header and the wording are the web app's own, taken from its bundle -
/// not a shape of our own that merely looks like a CSV.
String buildCsv(MoneyData d) => csvFor(d);

/// The name says what is inside: the range the file covers, or the day it was
/// exported when there is nothing to cover.
String csvFilename(MoneyData d, DateTime now) {
  final List<Entry> rows = List<Entry>.of(d.entries)..sort((Entry a, Entry b) => a.date.compareTo(b.date));
  if (rows.isEmpty) {
    return 'moneyday-export-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.csv';
  }
  return 'moneyday-${rows.first.date}_to-${rows.last.date}.csv';
}
