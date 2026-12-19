/// His name, his phone and his picture's key belong to the account, not to the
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
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A profile row as the database hands it over: every column the project has.
Row _row({
  String? name,
  String? nameEn,
  String? phone,
  String? avatar,
  String lang = 'en',
  String theme = 'dark',
  bool withNameEn = true,
}) => <String, dynamic>{
  'id': 'user-1',
  'display_name': name,
  if (withNameEn) 'name_en': nameEn,
  'phone': phone,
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

  test('signing in brings his names, his phone and his picture back', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row(
      name: 'أحمد سمير',
      nameEn: 'Ahmed Samir',
      phone: '01000000000',
      avatar: 'pFROMACCOUNT',
    );
    await s.pullProfile();
    expect(s.data.settings.name, 'أحمد سمير');
    expect(s.data.settings.nameEn, 'Ahmed Samir');
    expect(s.data.settings.phone, '01000000000');
    expect(s.avatarKey, 'pFROMACCOUNT');
  });

  test(
    'what the account never received is written up from this phone',
    () async {
      final MoneyStore s = await _phone();
      await s.setProfile(name: 'Ahmed', phone: '0100');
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
      expect(sent.last['phone'], '0100');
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

  test(
    'a refusal is shown in the database\'s words and not retried forever',
    () async {
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async => _row();
      await s.pullProfile();
      MoneyStore.saveProfileOverride = (Row patch) async =>
          throw RemoteRejected(
            '42501',
            'That change is not allowed on this account.',
          );

      await s.setProfile(name: 'Ahmed');
      await s.pushProfileNow();

      expect(s.lastSyncError, 'That change is not allowed on this account.');
      expect(s.settingsChanged.contains('name'), isFalse);
    },
  );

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

  test('a picture that never reached the account is sent on the next save', () async {
    final MoneyStore s = await _phone();
    s.databaseMode = true;
    MoneyStore.readProfileOverride = () async => _row();
    await s.pullProfile();
    final List<Row> sent = <Row>[];
    MoneyStore.saveProfileOverride = (Row patch) async => sent.add(patch);
    readPictureForTests = (String key) async =>
        Uint8List.fromList(<int>[1, 2, 3]);
    uploadAvatarOverride = (Uint8List bytes) async => 'user-1/avatar.jpg';

    // The picker stored the picture and the upload failed: the phone keeps the
    // picture, and the account's column is still empty.
    await s.setAvatar('pLOCALKEY');
    expect(s.data.settings.avatar, '');
    await s.pushProfileNow();

    expect(s.data.settings.avatar, 'user-1/avatar.jpg');
    expect(sent.last['avatar_path'], 'user-1/avatar.jpg');
    readPictureForTests = null;
    uploadAvatarOverride = null;
  });

  test(
    'a phone that never held the picture fetches it into its own folder',
    () async {
      final List<MethodCall> calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('moneyday/files'), (
            MethodCall call,
          ) async {
            calls.add(call);
            if (call.method == 'readAttachment') return null;
            if (call.method == 'saveAttachment') return true;
            return null;
          });
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async =>
          _row(name: 'Ahmed', avatar: 'user-1/avatar.jpg');
      downloadAvatarOverride = (String path) async =>
          Uint8List.fromList(<int>[9, 9, 9]);

      await s.pullProfile();
      await s.ensureAvatarBytes();

      expect(s.data.settings.avatar, 'user-1/avatar.jpg');
      expect(s.avatarKey, localKeyForPath('user-1/avatar.jpg'));
      final MethodCall wrote = calls.firstWhere(
        (MethodCall c) => c.method == 'saveAttachment',
      );
      expect((wrote.arguments as Map<Object?, Object?>)['scope'], isNotEmpty);
      downloadAvatarOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('moneyday/files'),
            null,
          );
    },
  );

  test(
    'the profile lives on the account, and nothing of it on the phone',
    () async {
      final MoneyStore s = await _phone();
      s.databaseMode = true;
      MoneyStore.readProfileOverride = () async =>
          _row(name: 'Ahmed', phone: '0100', avatar: 'p1');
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
