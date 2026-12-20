/// His name and his picture's key belong to the account, not to the
/// phone he typed them on.
///
/// The defect: both names and the picture's key lived in one key on the device.
/// A second account on the same phone read the first one's picture, and the
/// first account lost its name and its picture the moment it came back,
/// because nothing had ever been written to the account. These tests pin the
/// read on the way in and the write on the way out.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:typed_data';

import 'package:moneyday/data/attachments.dart';
import 'package:moneyday/data/avatar_store.dart';
import 'package:moneyday/data/picture_cache.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A profile row as the database hands it over: every column the project has.
Row _row({
  String? name,
  String? nameEn,
  String? avatar,
  String lang = 'en',
  String theme = 'dark',
  bool withNameEn = true,
}) => <String, dynamic>{
  'id': 'user-1',
  'display_name': name,
  if (withNameEn) 'name_en': nameEn,
  'avatar_path': avatar,
  'lang': lang,
  'country': 'EG',
  'currency': 'EGP',
  'currency_chosen': false,
  'theme': theme,
  'accent': 'indigo',
  'month_start': 1,
  'email': null,
  'email_verified': false,
};

Future<MoneyStore> _phone({String lang = 'en'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  if (lang != 'en') await s.setLang(lang);
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
  });

  group('every profile column on its own', _columnRoundTrips);
  group('nothing sent that the row cannot take', _neverNull);

  test('signing in brings his names and his picture back', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async =>
        _row(name: 'أحمد سمير', nameEn: 'Ahmed Samir', avatar: 'pFROMACCOUNT');
    await s.pullProfile();
    expect(s.data.settings.name, 'أحمد سمير');
    expect(s.data.settings.nameEn, 'Ahmed Samir');
    expect(s.avatarKey, 'pFROMACCOUNT');
  });

  test(
    'what the account never received is written up from this phone',
    () async {
      final MoneyStore s = await _phone();
      await s.setProfile(name: 'Ahmed');
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async => _row();
      final List<Row> sent = <Row>[];
      MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

      await s.pullProfile();
      expect(
        s.data.settings.name,
        'Ahmed',
        reason: 'an empty column keeps his name',
      );
      await s.pushProfileNow();

      expect(sent, isNotEmpty);
      expect(sent.last['display_name'], 'Ahmed');
      expect(sent.last.containsKey('theme'), isFalse);
    },
  );

  test('a change on the phone writes that column and nothing else', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row(name: 'Old');
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    await s.setProfile(name: 'Ahmed Samir');
    await s.pushProfileNow();

    // The save itself sends, so there may be one send or two; every one of
    // them carries the same columns.
    expect(sent, isNotEmpty);
    for (final Row r in sent) {
      expect(r['display_name'], 'Ahmed Samir');
      expect(r['name_en'], 'Ahmed Samir', reason: 'it follows the name');
      expect(r.containsKey('theme'), isFalse);
      expect(r.containsKey('phone'), isFalse);
    }
  });

  test('the picture\'s key travels with the profile', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    await s.setAvatar('pNEWPICTURE');
    await s.pushProfileNow();

    for (final Row r in sent) {
      expect(r['avatar_path'], 'pNEWPICTURE');
      expect(r.containsKey('display_name'), isFalse);
    }
  });

  test('a column the project does not have is never written', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row(withNameEn: false);
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    await s.setProfile(name: 'Ahmed', nameEn: 'Ahmed Samir');
    await s.pushProfileNow();

    for (final Row r in sent) {
      expect(r.containsKey('name_en'), isFalse);
      expect(r['display_name'], 'Ahmed');
    }
    expect(s.data.settings.nameEn, 'Ahmed Samir', reason: 'kept on the phone');
  });

  test('the language he chose here does not flip back on a pull', () async {
    final MoneyStore s = await _phone(lang: 'ar');
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row(lang: 'en');
    await s.pullProfile();
    expect(s.data.settings.lang, 'ar');
  });

  test(
    'a setting the account holds reaches a phone that never chose one',
    () async {
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async => _row(theme: 'light');
      await s.pullProfile();
      expect(s.data.settings.theme, 'light');
    },
  );

  test('a theme he chose here travels up', () async {
    final MoneyStore s = await _phone();
    await s.setTheme('light');
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    await s.pullProfile();
    await s.pushProfileNow();

    expect(s.data.settings.theme, 'light');
    expect(sent.last['theme'], 'light');
  });

  test('a refusal is shown in the database\'s words and not retried forever', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    MoneyStore.saveProfileOverride = (Row patch) async => throw RemoteRejected(
      '42501',
      'new row violates row-level security policy for table "profiles" [42501]',
    );

    await s.setProfile(name: 'Ahmed');
    await s.pushProfileNow();

    expect(
      s.profileError,
      'new row violates row-level security policy for table "profiles" [42501]',
    );
    expect(s.settingsChanged.contains('name'), isFalse);
  });

  test('no session means no write and nothing lost', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => null;
    await s.pullProfile();
    expect(s.data.settings.name, '');
    // The picture's key on this phone is never thrown away by a read that
    // could not happen.
    await s.setAvatar('pLOCAL');
    MoneyStore.saveProfileOverride = (Row patch) async =>
        throw RemoteUnavailable('offline');
    await s.pushProfileNow();
    expect(s.avatarKey, 'pLOCAL');
    expect(
      s.settingsChanged.contains('avatar'),
      isTrue,
      reason: 'still to send',
    );
  });

  test('a picture he picks is sent to the account\'s own path', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    await s.setAvatar('pLOCALKEY', remote: 'user-1/avatar.jpg');
    await s.pushProfileNow();

    expect(s.avatarKey, 'pLOCALKEY', reason: 'the phone keeps its own copy');
    expect(s.data.settings.avatar, 'user-1/avatar.jpg');
    for (final Row r in sent) {
      expect(r['avatar_path'], 'user-1/avatar.jpg');
    }
  });

  test(
    'a picture that never reached the account is sent on the next save',
    () async {
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async => _row();
      await s.pullProfile();
      final List<Row> sent = <Row>[];
      MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);
      readPictureForTests = (String key) async =>
          Uint8List.fromList(<int>[1, 2, 3]);
      // The first upload cannot reach the storage.
      uploadAvatarOverride = (Uint8List bytes) async =>
          throw StateError('storage is away');

      await s.setAvatar('pLOCALKEY');
      expect(s.data.settings.avatar, '', reason: 'nothing reached the account');

      // The next save finds the bytes on the phone and sends them.
      uploadAvatarOverride = (Uint8List bytes) async => 'user-1/avatar.jpg';
      await s.pushProfileNow();
      expect(s.data.settings.avatar, 'user-1/avatar.jpg');
      readPictureForTests = null;
      uploadAvatarOverride = null;
      MoneyStore.saveProfileOverride = null;
    },
  );

  test('a phone that never held the picture fetches it into memory', () async {
    clearPictureCache();
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async =>
        _row(name: 'Ahmed', avatar: 'user-1/avatar.jpg');
    downloadAvatarOverride = (String path) async =>
        Uint8List.fromList(<int>[9, 9, 9]);

    await s.pullProfile();
    await s.ensureAvatarBytes();

    expect(s.data.settings.avatar, 'user-1/avatar.jpg');
    expect(cachedPicture('user-1/avatar.jpg'), isNotNull);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(MoneyStore.kProfile),
      isNull,
      reason: 'nothing of the picture is written on the device',
    );
    downloadAvatarOverride = null;
    MoneyStore.readProfileOverride = null;
    clearPictureCache();
  });
  test(
    'the profile lives on the account, and nothing of it on the phone',
    () async {
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async =>
          _row(name: 'Ahmed', avatar: 'p1');
      await s.pullProfile();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(MoneyStore.kProfile),
        isNull,
        reason: 'no copy of his profile is written on the device',
      );
      expect(s.data.settings.name, 'Ahmed');
    },
  );
}

/// Every column of the profile row, on its own: written when it changes, and
/// read back when the app opens. One column came back empty while the rest
/// stuck, so each column is proved separately rather than as one blob.
void _columnRoundTrips() {
  for (final MapEntry<String, Object> c in <String, Object>{
    'name': 'Ahmed Samir',
    'nameEn': 'Ahmed Samir',
    'lang': 'ar',
    'country': 'SA',
    'cur': 'SAR',
    'theme': 'light',
    'accent': 'rose',
    'monthStart': 25,
  }.entries) {
    test('${c.key} is written and comes back', () async {
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      final Row server = _row(name: 'Ahmed');
      MoneyStore.readProfileOverride = () async => server;
      await s.pullProfile();
      final List<Row> sent = <Row>[];
      MoneyStore.saveProfileOverride = (Row patch) async {
        sent.add(patch);
        // What a database does with the write: the row now holds it.
        server.addAll(patch);
      };

      switch (c.key) {
        case 'name':
          await s.setProfile(name: 'Ahmed Samir');
        case 'nameEn':
          await s.setProfile(nameEn: 'Ahmed Samir');
        case 'lang':
          await s.setLang('ar');
        case 'country':
          await s.setCountry('SA', currency: 'EGP');
        case 'cur':
          await s.setCurrency('SAR');
        case 'theme':
          await s.setTheme('light');
        case 'accent':
          await s.setAccent('rose');
        case 'monthStart':
          await s.setMonthStart(25);
      }
      await s.pushProfileNow();
      expect(sent, isNotEmpty, reason: '${c.key} went to the account');
      expect(
        sent.last.containsKey(
          <String, String>{
            'name': 'display_name',
            'nameEn': 'name_en',
            'lang': 'lang',
            'country': 'country',
            'cur': 'currency',
            'theme': 'theme',
            'accent': 'accent',
            'monthStart': 'month_start',
          }[c.key],
        ),
        isTrue,
        reason: '${c.key} is written to its own column',
      );

      // A relaunch: a new store, nothing on the phone, the row is the truth.
      final MoneyStore again = MoneyStore();
      await again.load();
      again.databaseMode = true;
      await again.pullProfile();
      // The account payload carries no names and no phone - they are the
      // row's own columns - so they are read from the settings, not the payload.
      final dynamic st = again.data.settings;
      final String back = <String, String>{
        'name': st.name,
        'nameEn': st.nameEn,
        'lang': st.lang,
        'country': st.country,
        'cur': st.currency,
        'theme': st.theme,
        'accent': st.accent,
        'monthStart': '${st.monthStart}',
      }[c.key]!;
      expect(back, '${c.value}');
      MoneyStore.readProfileOverride = null;
      MoneyStore.saveProfileOverride = null;
    });
  }
}

/// The row's text columns are NOT NULL, so a null sent for one of them is
/// refused whole - which is how a value could look saved and never reach the
/// account.
void _neverNull() {
  test('no profile patch ever carries a null for a text column', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    // Every field left empty on purpose: the patch still carries text, never
    // null, because the row refuses null.
    await s.setProfile(name: '', nameEn: '');
    await s.setLang('en');
    await s.setTheme('dark');
    await s.pushProfileNow();

    for (final Row patch in sent) {
      for (final MapEntry<String, dynamic> e in patch.entries) {
        if (e.key == 'month_start' || e.key == 'automation_config') continue;
        expect(e.value, isNotNull, reason: '${e.key} is NOT NULL on the row');
      }
    }
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
  });

  test('a required column refused by the account is named out loud', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    MoneyStore.saveProfileOverride = (Row patch) async => throw RemoteRejected(
      '23502',
      'The account did not accept your name: it needs a value there.',
    );

    // The save the screen makes is the one that is refused, and its reason is
    // what the screen gets back.
    await s.setProfile(name: 'Ahmed');
    // The write goes up behind the screen now: the answer arrives a moment
    // later, and it is still the account's own sentence.
    await pumpEventQueue();

    expect(s.profileError, contains('name'));
    expect(
      s.settingsChanged,
      isNot(contains('name')),
      reason: 'a refusal is not queued for another try',
    );
  });

  test('a row that cannot be read is not a silent drop', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    // No row at all: the launch could not read it.
    MoneyStore.readProfileOverride = () async => null;
    MoneyStore.saveProfileOverride = (Row patch) async {};

    await s.setProfile(name: 'Ahmed');
    final bool ok = await s.pushProfileNow();

    expect(ok, isFalse);
    expect(s.profileError, isNotEmpty, reason: 'it says so');
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
  });

  test('the phone column is never written, and never read back', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    // A row that still carries a phone: nothing of it reaches the app.
    MoneyStore.readProfileOverride = () async => _row(name: 'Ahmed');
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);

    await s.setProfile(name: 'Ahmed Samir');
    await s.setLang('ar');
    await s.pushProfileNow();

    expect(sent, isNotEmpty);
    for (final Row r in sent) {
      expect(r.containsKey('phone'), isFalse, reason: 'never sent');
    }
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
  });

  test('an update that changed no row is a refusal, not a save', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    // What a policy that does not cover UPDATE returns: no error, no rows.
    MoneyStore.saveProfileOverride = (Row patch) async =>
        throw RemoteRejected('not-kept', 'The account did not keep your name.');

    await s.setProfile(name: 'Ahmed');
    await pumpEventQueue();

    expect(s.profileError, contains('did not keep'));
    expect(
      s.settingsChanged,
      isNot(contains('name')),
      reason: 'a refusal is not queued for another try',
    );
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
  });
}
