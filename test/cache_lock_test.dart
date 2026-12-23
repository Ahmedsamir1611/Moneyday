/// The ledger on the phone, read and written through the lock.
///
/// These are the tests for the part that can lose his rows: what a launch does
/// to a cache written before the lock existed, what it does when the key is
/// gone, and what a save writes. The phone's Keystore is faked - a value goes in
/// and comes back unchanged, or cannot be opened at all - because the Keystore
/// itself is the platform's, not ours.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/display_cache.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/prefs_view.dart';
import 'package:moneyday/data/local_cache.dart';
import 'package:moneyday/data/secure.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phone {
  bool keyed = true;

  Future<String?> seal(String account, String plain) async {
    if (!keyed) return null;
    return '${Secure.prefix}b64:${base64Encode(utf8.encode('$account|$plain'))}';
  }

  Future<String?> open(String account, String value) async {
    if (!keyed) return null;
    try {
      final String both = utf8.decode(
        base64Decode(value.substring('${Secure.prefix}b64:'.length)),
      );
      final int cut = both.indexOf('|');
      if (both.substring(0, cut) != account) return null;
      return both.substring(cut + 1);
    } catch (_) {
      return null;
    }
  }

  void install() {
    Secure.testSeal = seal;
    Secure.testOpen = open;
    Secure.testSelfTest = (String _) async => keyed;
    Secure.testHasKey = (String _) async => keyed;
  }
}

const String _rows = '[{"id":"e1","amount":250.5,"occurred_on":"2026-12-01"}]';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Phone phone;
  setUp(() {
    phone = _Phone()..install();
    Secure.enable();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });
  tearDown(() {
    Secure.resetForTest();
    Secure.enabled = false;
  });

  test('a launch seals the rows that were already there and reads them back', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(LocalCache.kSchema, LocalCache.schema);
    await prefs.setString(LocalCache.keyOf('entries'), _rows);

    final CacheRead read = await LocalCache.secure(prefs, account: 'a@b');

    expect(read.locked, isFalse);
    expect(read.ledger.visible('entries').length, 1);
    expect(
      read.ledger.visible('entries').first['amount'],
      250.5,
      reason: 'the row came back through the lock',
    );
    expect(prefs.getString(LocalCache.keyOf('entries')), isNull);
    expect(prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries'))), isNotNull);
    expect(prefs.getBool(LocalCache.kSealed), isTrue);
  });

  test('the move happens once; a second launch reads and does not write', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(LocalCache.kSchema, LocalCache.schema);
    await prefs.setString(LocalCache.keyOf('entries'), _rows);
    await LocalCache.secure(prefs, account: 'a@b');
    final String sealed = prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries')))!;

    final CacheRead again = await LocalCache.secure(prefs, account: 'a@b');

    expect(again.ledger.visible('entries').length, 1);
    expect(
      prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries'))),
      sealed,
      reason: 'the value was re-sealed on a launch that had nothing to do',
    );
  });

  test('a key that is gone reports locked, keeps the bytes, and shows nothing empty', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(LocalCache.kSchema, LocalCache.schema);
    await prefs.setString(LocalCache.keyOf('entries'), _rows);
    await LocalCache.secure(prefs, account: 'a@b');
    final String sealed = prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries')))!;

    phone.keyed = false;
    final CacheRead read = await LocalCache.secure(prefs, account: 'a@b');

    expect(read.locked, isTrue);
    expect(read.ledger.visible('entries'), isEmpty);
    expect(
      prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries'))),
      sealed,
      reason: 'the sealed value was overwritten or deleted',
    );
  });

  test('a save writes under the lock and leaves no plaintext behind', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final Ledger ledger = Ledger();
    ledger.put('entries', <String, dynamic>{
      'id': 'e1',
      'amount': 250.5,
      'occurred_on': '2026-12-01',
    });

    await LocalCache.save(prefs, ledger, account: 'a@b');

    expect(prefs.getString(LocalCache.keyOf('entries')), isNull);
    final String sealed = prefs.getString(LocalCache.sealedOf(LocalCache.keyOf('entries')))!;
    expect(sealed, startsWith(Secure.prefix));
    final CacheRead read = await LocalCache.load(prefs, account: 'a@b');
    expect(read.ledger.visible('entries').first['amount'], 250.5);
  });

  test('a save that cannot seal still writes the row, in plaintext', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    phone.keyed = false;
    final Ledger ledger = Ledger();
    ledger.put('entries', <String, dynamic>{'id': 'e1', 'amount': 10});

    await LocalCache.save(prefs, ledger, account: 'a@b');

    expect(
      prefs.getString(LocalCache.keyOf('entries')),
      contains('"amount":10'),
      reason: 'the row was dropped rather than written without the lock',
    );
  });

  test('the display copy is sealed too, and reads back the same rows', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final MoneyData data = MoneyData(
      settings: Settings(monthStart: 25),
      accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
      categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
      budgets: <String, double>{'food': 100},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[
        Entry(id: 'e1', date: '2026-12-01', amount: 250.5, type: 'out', categoryId: 'food', accountId: 'a1'),
      ],
    );

    await DisplayCache.save(prefs, owner: 'a@b', data: data);

    // Nothing readable left behind: the plaintext keys are gone and the sealed
    // copies are what hold the data.
    for (final String key in <String>[
      DisplayCache.kMeta,
      for (final String table in DisplayCache.tables) DisplayCache.keyOf(table),
    ]) {
      expect(prefs.getString(key), isNull, reason: '$key is still plaintext');
      expect(prefs.getString(DisplayCache.sealedOf(key)), isNotNull);
    }
    final Map<String, dynamic>? back = await DisplayCache.read(
      LivePrefs(prefs),
      owner: 'a@b',
    );
    expect(back, isNotNull);
    expect((back!['entries'] as List<dynamic>).length, 1);
    expect((back['accounts'] as List<dynamic>).length, 1);
  });

  test('a display copy that cannot be opened draws nothing rather than a half account', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final MoneyData data = MoneyData(
      settings: Settings(monthStart: 25),
      accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
    );
    await DisplayCache.save(prefs, owner: 'a@b', data: data);
    phone.keyed = false;
    expect(await DisplayCache.read(LivePrefs(prefs), owner: 'a@b'), isNull);
  });

  test('a display copy that cannot be sealed is not written at all', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    phone.keyed = false;
    final MoneyData data = MoneyData(
      settings: Settings(monthStart: 25),
      accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
    );
    await DisplayCache.save(prefs, owner: 'a@b', data: data);
    for (final String key in <String>[
      DisplayCache.kMeta,
      for (final String table in DisplayCache.tables) DisplayCache.keyOf(table),
    ]) {
      expect(prefs.getString(key), isNull, reason: '$key was written in the clear');
      expect(prefs.getString(DisplayCache.sealedOf(key)), isNull);
    }
  });

  test('a phone that cannot seal migrates nothing and reads what is there', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(LocalCache.kSchema, LocalCache.schema);
    await prefs.setString(LocalCache.keyOf('entries'), _rows);
    phone.keyed = false;

    final CacheRead read = await LocalCache.secure(prefs, account: 'a@b');

    expect(read.locked, isFalse);
    expect(read.ledger.visible('entries').length, 1);
    expect(prefs.getString(LocalCache.keyOf('entries')), _rows);
    expect(prefs.getBool(LocalCache.kSealed), isNull);
  });
}
