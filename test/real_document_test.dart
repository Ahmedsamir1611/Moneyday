/// The real document, through the real load path, then a save that changes
/// nothing - and a save that changes one category cell.
///
/// This is the check that has failed three times in fixtures: tests passed while
/// his document was rewritten. It runs his actual file, not a shape someone
/// wrote to match the code.
///
/// DOC=/path/to/document.json flutter test test/real_document_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _defaultDoc =
    '/downloads/moneyday-account-document-20261217-1425-bc3a0e17.json';

Map<String, dynamic> loadRaw(String path) {
  final dynamic j = jsonDecode(File(path).readAsStringSync());
  final dynamic inner = j is Map<String, dynamic> ? (j['data'] ?? j) : j;
  final Map<String, dynamic> out = <String, dynamic>{};
  (inner as Map<String, dynamic>).forEach((String k, dynamic v) {
    // Only the seven keys this app knows, with the server's own names.
    if (kServerKeys.containsValue(k) || kServerKeys.containsKey(k)) out[k] = v;
  });
  return out;
}

Future<MoneyStore> storeFor(Map<String, dynamic> raw) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  final Map<String, dynamic> decoded = decodePayload(raw);
  s.data = MoneyStore.fromPayload(decoded);
  s.noteAccountCopy(decoded);
  return s;
}

String _serverKey(String short) => kServerKeys[short] ?? short;

void main() {
  final String path = Platform.environment['DOC'] ?? _defaultDoc;
  final bool have = File(path).existsSync();

  test('the document file is there', () {
    expect(have, isTrue, reason: 'no document at $path');
  }, skip: have ? false : 'no document at $path');

  test('a save that changes nothing sends every key back byte-identical', () async {
    final Map<String, dynamic> raw = loadRaw(path);
    final MoneyStore s = await storeFor(raw);
    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodePayload(raw),
      local: s.localPayloadForAccount(),
      settingsChanged: s.settingsChanged,
      newRows: s.newRows,
      categoriesChanged: s.categoriesDirty,
    );
    final List<String> diffs = <String>[];
    for (final String key in raw.keys) {
      if (sent[key] != raw[key]) diffs.add(key);
    }
    final Map<String, dynamic> cats = decodePayload(raw);
    final int catRows =
        (cats['categories'] as List<dynamic>? ?? <dynamic>[]).length;
    final int entryRows =
        (cats['entries'] as List<dynamic>? ?? <dynamic>[]).length;
    final int goalRows =
        (cats['goals'] as List<dynamic>? ?? <dynamic>[]).length;
    print('DOC $path');
    print('ROWS categories=$catRows entries=$entryRows goals=$goalRows');
    print('DIFFS ${diffs.isEmpty ? 'none' : diffs.join(', ')}');
    expect(
      diffs,
      isEmpty,
      reason:
          'a save that changes nothing must not change anything: ${diffs.join(', ')}',
    );
  });

  test('changing one category cell moves exactly that cell', () async {
    final Map<String, dynamic> raw = loadRaw(path);
    final MoneyStore s = await storeFor(raw);
    final List<Entry> entries = s.data.entries;
    expect(entries, isNotEmpty);
    final Entry first = entries.first;
    final String target = s.data.categories
        .firstWhere((Category c) => c.id != first.categoryId)
        .id;
    await s.upsertEntry(first.copyWith(categoryId: target));

    final Map<String, dynamic> sent = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decodePayload(raw),
      local: s.localPayloadForAccount(),
      settingsChanged: s.settingsChanged,
      newRows: s.newRows,
      categoriesChanged: s.categoriesDirty,
    );
    final List<String> otherKeys = <String>[
      for (final String k in raw.keys)
        if (k != _serverKey('entries') && sent[k] != raw[k]) k,
    ];
    final List<dynamic> before =
        jsonDecode(raw[_serverKey('entries')] as String) as List<dynamic>;
    final List<dynamic> after =
        jsonDecode(sent[_serverKey('entries')] as String) as List<dynamic>;
    int differingRows = 0;
    int differingCells = 0;
    for (int i = 0; i < before.length; i++) {
      final dynamic a = before[i];
      final dynamic b = i < after.length ? after[i] : null;
      if (jsonEncode(a) == jsonEncode(b)) continue;
      differingRows++;
      if (a is List && b is List) {
        final int n = a.length > b.length ? a.length : b.length;
        for (int c = 0; c < n; c++) {
          final dynamic x = c < a.length ? a[c] : null;
          final dynamic y = c < b.length ? b[c] : null;
          if ('$x' != '$y') differingCells++;
        }
      } else {
        differingCells++;
      }
    }
    print(
      'ENTRIES rows before=${before.length} after=${after.length} differingRows=$differingRows differingCells=$differingCells',
    );
    String idOf(dynamic r) => '${r is List ? r[0] : (r as Map)['id']}';
    final Set<String> beforeIds = <String>{
      for (final dynamic r in before) idOf(r),
    };
    final Set<String> afterIds = <String>{
      for (final dynamic r in after) idOf(r),
    };
    print('LOST IDS ${beforeIds.difference(afterIds).take(15).toList()}');
    print('ADDED IDS ${afterIds.difference(beforeIds).take(15).toList()}');
    print(
      'OTHER KEYS CHANGED ${otherKeys.isEmpty ? 'none' : otherKeys.join(', ')}',
    );
    expect(
      otherKeys,
      isEmpty,
      reason: 'a categorising save must not touch another key',
    );
    expect(differingRows, 1, reason: 'exactly the one row he changed');
    expect(differingCells, 1, reason: 'exactly the one cell: the category');
    expect(after.length, before.length, reason: 'no row added or lost');
  });
}
