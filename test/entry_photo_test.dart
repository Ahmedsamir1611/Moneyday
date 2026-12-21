/// One picture per entry: the row keeps a key, the document carries it, and a
/// row with no picture stays exactly as it was.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/row_map.dart';

Entry _entry({String pic = ''}) => Entry(
  id: 'e1',
  date: '2026-12-19',
  amount: 75,
  type: 'out',
  categoryId: 'food',
  accountId: 'a1',
  merchant: 'بقالة',
  time: '14:20',
  pic: pic,
);

void main() {
  test('a picture key travels with the entry and comes back', () {
    final Entry e = _entry(pic: 'pic-abc123.jpg');
    final Map<String, dynamic> doc = e.toJson();
    expect(doc['p'], 'pic-abc123.jpg');
    expect(Entry.fromJson(doc).pic, 'pic-abc123.jpg');
  });

  test('an entry without a picture writes no key at all', () {
    final Map<String, dynamic> doc = _entry().toJson();
    expect(doc.containsKey('p'), isFalse);
    expect(Entry.fromJson(doc).pic, '');
  });

  test('a key on the phone never reaches the account, a path does', () {
    // A picture picked a moment ago is a key in this phone's folder. Sending it
    // would name a file the account cannot see, and waiting for the upload
    // before the row went up is what kept an entry on the phone while a picture
    // crawled. The row goes first without it; the path follows when it lands.
    final Map<String, dynamic> local = entryRow(_entry(pic: 'pabc123def456'));
    expect(local.containsKey('photo_key'), isFalse);
    final Map<String, dynamic> up = entryRow(_entry(pic: 'entries/u-1/e-1.webp'));
    expect(up['photo_key'], 'entries/u-1/e-1.webp');
    expect(entryFromRow(up).pic, 'entries/u-1/e-1.webp');
  });

  test('a row with no picture does not name the column at all', () {
    // The column comes with a migration. Naming it before that migration is
    // applied would make every save fail, so an entry without a picture leaves
    // it out and saves on both sides of it.
    final Map<String, dynamic> row = entryRow(_entry());
    expect(row.containsKey('photo_key'), isFalse);
    expect(entryFromRow(row).pic, '');
  });
}
