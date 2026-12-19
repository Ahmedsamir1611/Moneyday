/// The language choice did not survive a relaunch on a signed-in account.
///
/// setLang never marked 'lang' as changed on this device, so the merge let the
/// account's stored "en" win and the refusal check treated the change as one it
/// would not send. Every setting a user can change has to mark itself the same
/// way, so this file walks the whole list: the setter marks its own key, the
/// merge keeps the local value, and the save is not refused.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  return s;
}

/// What the account holds, as the server would return it.
Map<String, dynamic> _remote(Map<String, dynamic> settings) =>
    <String, dynamic>{
      'settings': settings,
      'entries': <dynamic>[],
      'accounts': <dynamic>[],
      'categories': <dynamic>[],
      'budgets': <String, dynamic>{},
      'goals': <dynamic>[],
      'bills': <dynamic>[],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('every setting marks itself as changed here', () {
    test('lang', () async {
      final MoneyStore s = await _store();
      await s.setLang('ar');
      expect(s.settingsChanged, contains('lang'));
      expect(s.data.settings.lang, 'ar');
    });

    test('theme', () async {
      final MoneyStore s = await _store();
      await s.setTheme('light');
      expect(s.settingsChanged, contains('theme'));
    });

    test('cur', () async {
      final MoneyStore s = await _store();
      await s.setCurrency('USD');
      expect(s.settingsChanged, contains('cur'));
    });

    test('country', () async {
      final MoneyStore s = await _store();
      await s.setCountry('SA', currency: 'SAR');
      expect(s.settingsChanged, contains('country'));
      expect(s.settingsChanged, contains('cur'));
    });

    test('accent', () async {
      final MoneyStore s = await _store();
      await s.setAccent('teal');
      expect(s.settingsChanged, contains('accent'));
    });

    test('name and phone', () async {
      // These two are this device's profile, not account settings: they are
      // kept locally and never sent, so no merge can overwrite them.
      final MoneyStore s = await _store();
      await s.setProfile(name: 'Ahmed', phone: '01000000000');
      expect(s.settingsChanged, containsAll(<String>['name', 'phone']));
      expect(s.data.settings.name, 'Ahmed');
    });

    test('monthStart', () async {
      final MoneyStore s = await _store();
      await s.setMonthStart(25);
      expect(s.settingsChanged, contains('monthStart'));
    });

    test('a picture is a change of the account\'s row', () async {
      // The bytes live in Storage and the row keeps their path, so a picture
      // that only ever lived on the phone is one he loses with the app.
      final MoneyStore s = await _store();
      await s.setAvatar('key-abc', remote: 'user-1/avatar.jpg');
      expect(s.settingsChanged, contains('avatar'));
      expect(s.data.settings.avatar, 'user-1/avatar.jpg');
    });
  });

  group('the merge keeps the choice this device made', () {
    // The account holds the default for every key; the device changes one.
    test('lang survives the account saying "en"', () async {
      final MoneyStore s = await _store();
      await s.setLang('ar');
      final Map<String, dynamic> merged = mergePayload(
        <String, dynamic>{'settings': s.data.settings.toJson()},
        _remote(<String, dynamic>{'lang': 'en', 'theme': 'dark', 'cur': 'EGP'}),
        settingsChanged: s.settingsChanged,
      );
      expect(
        (merged['settings'] as Map<String, dynamic>)['lang'],
        'ar',
        reason: 'his language is not the account default',
      );
    });

    test('theme, cur, accent, country, monthStart, name, phone', () async {
      final MoneyStore s = await _store();
      await s.setTheme('light');
      await s.setCurrency('USD');
      await s.setAccent('teal');
      await s.setCountry('SA', currency: 'SAR');
      await s.setMonthStart(25);
      await s.setProfile(name: 'Ahmed', phone: '01000000000');
      final Map<String, dynamic> merged = mergePayload(
        <String, dynamic>{'settings': s.data.settings.toJson()},
        _remote(<String, dynamic>{
          'lang': 'en',
          'theme': 'dark',
          'cur': 'EGP',
          'accent': 'indigo',
          'country': 'EG',
          'monthStart': 1,
          'avatar': '',
        }),
        settingsChanged: s.settingsChanged,
      );
      final Map<String, dynamic> got =
          merged['settings'] as Map<String, dynamic>;
      expect(got['theme'], 'light');
      expect(got['cur'], 'SAR', reason: 'the country brought its currency');
      expect(got['accent'], 'teal');
      expect(got['country'], 'SA');
      expect(got['monthStart'], 25);
      expect(got['avatar'], '', reason: 'no picture in the payload');
    });

    test(
      'a setting this device did not touch still belongs to the account',
      () {
        // The rule the marks exist for: a phone that started from defaults must
        // not rewrite his period, his name or his currency.
        final Map<String, dynamic> merged = mergePayload(
          <String, dynamic>{
            'settings': <String, dynamic>{'lang': 'en', 'monthStart': 1},
          },
          _remote(<String, dynamic>{'lang': 'ar', 'monthStart': 25}),
          settingsChanged: const <String>{},
        );
        final Map<String, dynamic> got =
            merged['settings'] as Map<String, dynamic>;
        expect(got['lang'], 'ar');
        expect(got['monthStart'], 25);
      },
    );
  });

  group('the save is not refused for a setting he changed', () {
    test('lang is not a change the account would lose', () async {
      final MoneyStore s = await _store();
      await s.setLang('ar');
      final Map<String, dynamic> remote = _remote(<String, dynamic>{
        'lang': 'en',
      });
      final Map<String, dynamic> merged = mergePayload(
        <String, dynamic>{'settings': s.data.settings.toJson()},
        remote,
        settingsChanged: s.settingsChanged,
      );
      expect(
        shrinkRefusal(merged, remote, settingsChanged: s.settingsChanged),
        isNull,
      );
      // Without the mark it is refused, which is the fault he measured: the
      // change never reached the account and the account's value came back.
      expect(
        shrinkRefusal(merged, remote, settingsChanged: const <String>{}),
        isNotNull,
      );
    });
  });

  test('a picture he picked is a key on the phone and a path on the account', () async {
    // The bytes are never carried inside the ledger: the phone holds the key of
    // its own copy, and the account's row holds the path in Storage.
    final MoneyStore s = await _store();
    expect(s.data.settings.toJson().containsKey('avatar'), isFalse);
    await s.setAvatar('key-abc', remote: 'user-1/avatar.jpg');
    expect(s.avatarKey, 'key-abc');
    expect(s.settingsChanged, contains('avatar'));
    expect(s.data.settings.avatar, 'user-1/avatar.jpg');

    // And nothing of it is left on the device: the path is on the account, and
    // the bytes are a cache that a launch fills again from there.
    final MoneyStore again = MoneyStore();
    await again.load();
    expect(again.avatarKey, isEmpty);
    expect(again.data.settings.avatar, isEmpty);
  });
}
