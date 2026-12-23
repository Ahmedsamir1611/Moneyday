/// The lock on the ledger, and the one-time move of his rows under it.
///
/// The phone's Keystore is faked here - a value goes in, comes out unchanged,
/// and a value whose key is gone cannot be opened - because what is being tested
/// is the part that decides what happens to his rows: what reads as plain, what
/// reads as sealed, what reads as locked, and whether a plaintext row is ever
/// deleted before a sealed copy has proved it holds the same thing.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/secure.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone whose key can be taken away, which is the case that matters.
class _Phone {
  bool keyed = true;

  Future<String?> seal(String account, String plain) async {
    if (!keyed) return null;
    return '${Secure.prefix}b64:${base64Encode(utf8.encode('$account|$plain'))}';
  }

  Future<String?> open(String account, String value) async {
    if (!keyed) return null;
    try {
      final String body = value.substring('${Secure.prefix}b64:'.length);
      final String both = utf8.decode(base64Decode(body));
      final int cut = both.indexOf('|');
      final String who = both.substring(0, cut);
      if (who != account) return null;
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

  test('a value written before the lock reads as plaintext, not as nothing', () async {
    final SecureValue v = await Secure.open('a@b', '[{"id":"1"}]');
    expect(v.state, SecureState.plain);
    expect(v.text, '[{"id":"1"}]');
  });

  test('a sealed value opens for the account that sealed it', () async {
    final String? sealed = await Secure.seal('a@b', '[{"id":"1"}]');
    expect(sealed, startsWith(Secure.prefix));
    final SecureValue v = await Secure.open('a@b', sealed);
    expect(v.state, SecureState.sealed);
    expect(v.text, '[{"id":"1"}]');
  });

  test('a sealed value with no key is locked, and is not an empty table', () async {
    final String? sealed = await Secure.seal('a@b', '[{"id":"1"}]');
    phone.keyed = false;
    final SecureValue v = await Secure.open('a@b', sealed);
    expect(v.state, SecureState.locked);
    expect(v.locked, isTrue);
    expect(v.text, isEmpty);
  });

  test('a sealed value opened with another account is locked, never re-sealed', () async {
    final String? sealed = await Secure.seal('a@b', '[{"id":"1"}]');
    final SecureValue v = await Secure.open('other@b', sealed);
    expect(v.state, SecureState.locked);
  });

  test('the migration seals the tables, compares them, then removes the plaintext', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt('moneyday.v2.schema', 2);
    await prefs.setString('moneyday.v2.entries', '[{"id":"1","amount":250.5}]');
    await prefs.setString('moneyday.v2.accounts', '[{"id":"a1"}]');
    await prefs.setString(
      'moneyday.v2.outbox',
      '[{"id":"o1"},{"id":"o2"}]',
    );

    final List<String> failed = await SecureMigration(
      prefs: prefs,
      account: 'a@b',
      keys: <String>['moneyday.v2.entries', 'moneyday.v2.accounts', 'moneyday.v2.outbox'],
    ).run();

    expect(failed, isEmpty);
    for (final String key in <String>[
      'moneyday.v2.entries',
      'moneyday.v2.accounts',
      'moneyday.v2.outbox',
    ]) {
      expect(prefs.getString(key), isNull, reason: '$key was not removed');
      final SecureValue v = await Secure.open(
        'a@b',
        prefs.getString(SecureMigration.sealedOf(key)),
      );
      expect(v.state, SecureState.sealed, reason: '$key does not open');
    }
    final SecureValue outbox = await Secure.open(
      'a@b',
      prefs.getString(SecureMigration.sealedOf('moneyday.v2.outbox')),
    );
    expect(
      outbox.text,
      '[{"id":"o1"},{"id":"o2"}]',
      reason: 'the outbox lost its order',
    );
  });

  test('when the phone cannot make a key, nothing is sealed and nothing is deleted', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('moneyday.v2.entries', '[{"id":"1"}]');
    phone.keyed = false;

    final List<String> failed = await SecureMigration(
      prefs: prefs,
      account: 'a@b',
      keys: <String>['moneyday.v2.entries'],
    ).run();

    expect(failed, <String>['moneyday.v2.entries']);
    expect(prefs.getString('moneyday.v2.entries'), '[{"id":"1"}]');
    expect(prefs.getString(SecureMigration.sealedOf('moneyday.v2.entries')), isNull);
  });

  test('a sealed copy that does not read back the same leaves the plaintext alone', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('moneyday.v2.entries', '[{"id":"1"}]');
    // A seal that silently loses a row is the failure this test exists for.
    Secure.testSeal = (String a, String p) async => '${Secure.prefix}b64:'
        '${base64Encode(utf8.encode('$a|[{"id":"2"}]'))}';

    final List<String> failed = await SecureMigration(
      prefs: prefs,
      account: 'a@b',
      keys: <String>['moneyday.v2.entries'],
    ).run();

    expect(failed, <String>['moneyday.v2.entries']);
    expect(
      prefs.getString('moneyday.v2.entries'),
      '[{"id":"1"}]',
      reason: 'his rows were deleted for a copy that does not hold them',
    );
  });

  test('a second run finishes what a stopped run left behind', () async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('moneyday.v2.entries', '[{"id":"1"}]');
    await prefs.setString(
      SecureMigration.sealedOf('moneyday.v2.entries'),
      (await Secure.seal('a@b', '[{"id":"1"}]'))!,
    );

    final List<String> failed = await SecureMigration(
      prefs: prefs,
      account: 'a@b',
      keys: <String>['moneyday.v2.entries'],
    ).run();

    expect(failed, isEmpty);
    expect(prefs.getString('moneyday.v2.entries'), isNull);
  });
}
