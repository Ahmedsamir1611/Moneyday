/// Starting empty is his decision; losing the old data is not.
///
/// Before the app stops reading the old document, it writes a copy to a file,
/// reads it back, and only then retires the document. Retired means ignored,
/// not deleted: the keys stay on the device exactly as they were, so the switch
/// destroys nothing.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the copy is written, read back, and the document is only ignored',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'money-tracker.settings.v1': '{"cur":"EGP","monthStart":1}',
      'money-tracker.entries.v1': '[{"id":"1","amount":500}]',
      'money-tracker.accounts.v1': '[{"id":"a1","name":"CIB"}]',
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    // The real writer needs the phone's documents folder, so the test hands in
    // a saver that does exactly what the real one promises: write, read back,
    // return the path only when the two are the same.
    final Map<String, String> written = <String, String>{};
    store.backupSaver = (String name, String content) async {
      written[name] = content;
      return '/files/backups/$name';
    };
    // Before the export the document is still read.
    expect(store.data.entries.length, 1);

    final String path = await store.exportLegacyDocument();
    expect(path, isNotEmpty, reason: 'a copy that cannot be read back is no copy');
    expect(store.documentRetired, isTrue);
    expect(store.legacyExportAt, isNotNull, reason: 'the row says when it was made');
    expect(store.legacyExportPath, path);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // Nothing was deleted: every old key is still there, untouched.
    expect(prefs.getString('money-tracker.entries.v1'), isNotNull);
    expect(prefs.getString('money-tracker.accounts.v1'), isNotNull);
    // And the copy holds the same document.
    expect(written.length, 1);
    final Map<String, dynamic> copy =
        jsonDecode(written.values.single) as Map<String, dynamic>;
    expect(copy['money-tracker.entries.v1'], contains('500'));
    expect(copy['money-tracker.accounts.v1'], contains('CIB'));
    expect(prefs.getString('money-tracker.legacy-export.v1'), path);
  });

  test('a retired document is not read into the model', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'money-tracker.settings.v1': '{"cur":"EGP","monthStart":1}',
      'money-tracker.entries.v1': '[{"id":"1","amount":500}]',
      'money-tracker.document-retired.v1': true,
    });
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(store.data.entries, isEmpty, reason: 'the new database is the truth');
    // The keys are still on the device, which is the point.
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('money-tracker.entries.v1'), isNotNull);
  });

  test('with nothing to copy nothing is retired', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MoneyStore store = MoneyStore();
    await store.load();
    expect(await store.exportLegacyDocument(), isEmpty);
    expect(store.documentRetired, isFalse);
  });
}
