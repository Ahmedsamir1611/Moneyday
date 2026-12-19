/// Putting back a copy the phone set aside - and only ever the signed-in
/// account's own.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/stash_restore.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _mine =
    'money-tracker.stash.v1.ahmed@example.com.2026-12-19T23-10-00';
const String _theirs =
    'money-tracker.stash.v1.someone@example.com.2026-12-19T23-20-00';

String _held(String accountId, {bool withOp = true}) =>
    jsonEncode(<String, dynamic>{
      LocalCache.keyOf('accounts'): jsonEncode(<dynamic>[
        <String, dynamic>{'id': accountId, 'name': 'Cash', 'opening': 500},
      ]),
      LocalCache.keyOf('entries'): jsonEncode(<dynamic>[]),
      if (withOp)
        LocalCache.kOutbox: jsonEncode(<dynamic>[
          <String, dynamic>{
            'id': 'op-1',
            'table': 'accounts',
            'kind': 'insert',
            'row': <String, dynamic>{
              'id': accountId,
              'name': 'Cash',
              'opening': 500,
            },
            'match': <String, dynamic>{'id': accountId},
          },
        ]),
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('another account\'s copy is never listed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _mine: _held('a1'),
      _theirs: _held('b1'),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<StashCopy> copies = stashCopiesFor(prefs, 'ahmed@example.com');
    expect(copies, hasLength(1));
    expect(copies.single.key, _mine);
  });

  test('two copies for one account are one card, the newest', () async {
    const String older =
        'money-tracker.stash.v1.ahmed@example.com.2026-12-19T22-40-00';
    SharedPreferences.setMockInitialValues(<String, Object>{
      older: _held('a0'),
      _mine: _held('a1'),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<StashCopy> copies = stashCopiesFor(prefs, 'ahmed@example.com');
    expect(copies, hasLength(1), reason: 'one card per account');
    expect(copies.single.key, _mine, reason: 'the newest');
  });

  test('the list says what is inside', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _mine: _held('a1'),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final StashCopy copy = stashCopiesFor(prefs, 'ahmed@example.com').single;
    expect(copy.accounts, 1);
    expect(copy.entries, 0);
    expect(copy.pendingWrites, 1);
    expect(copy.at, isNotNull);
  });

  test('restoring puts the rows and the waiting write back', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _mine: _held('a1'),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? failed = await restoreStash(
      prefs,
      key: _mine,
      address: 'ahmed@example.com',
    );
    expect(failed, isNull);
    expect(prefs.getString(LocalCache.keyOf('accounts')), contains('a1'));
    expect(prefs.getString(LocalCache.kOutbox), contains('op-1'));
  });

  test('a copy for another address cannot be restored', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _theirs: _held('b1'),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? failed = await restoreStash(
      prefs,
      key: _theirs,
      address: 'ahmed@example.com',
    );
    expect(failed, isNotNull);
    expect(prefs.getString(LocalCache.keyOf('accounts')), isNull);
  });

  test('restoring twice does not duplicate a row', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      _mine: _held('a1'),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await restoreStash(prefs, key: _mine, address: 'ahmed@example.com');
    await restoreStash(prefs, key: _mine, address: 'ahmed@example.com');
    final List<dynamic> rows = jsonDecode(
      prefs.getString(LocalCache.keyOf('accounts'))!,
    ) as List<dynamic>;
    expect(rows, hasLength(1));
  });
}
