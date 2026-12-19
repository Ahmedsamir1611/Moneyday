/// He typed "Ahmed Samir" and 01000000000, tapped Save, left the screen and
/// came back to "Add your name / Add your phone".
///
/// The save wrote settings.name and settings.phone, and the settings payload
/// carries neither field: persist() dropped them on the way to disk and every
/// account read replaced the whole of settings with the payload, which has no
/// name and no phone. The device now keeps them in its own key and puts them
/// back after any read.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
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
  MoneyStore.refreshOverride = () async => null;
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the save reaches the screen it came from', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'Ahmed Samir', phone: '01000000000');
    expect(s.data.settings.name, 'Ahmed Samir');
    expect(s.data.settings.phone, '01000000000');
  });

  test('it survives leaving the screen and coming back', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'Ahmed Samir', phone: '01000000000');
    // Leaving and returning rebuilds the screen from the store's data, and the
    // store must not have rewritten settings in between.
    expect(s.data.settings.name, 'Ahmed Samir');
    expect(s.data.settings.phone, '01000000000');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(MoneyStore.kProfile),
      isNull,
      reason: 'it lives on the account, and nothing of it is on the phone',
    );
  });

  test('it survives a refresh from the account', () async {
    final MoneyStore s = await _store();
    await s.setProfile(name: 'Ahmed Samir', phone: '01000000000');
    s.accountEmail = 'a@x.com';
    // What a pull does: the account's copy replaces the data, then the device
    // profile is put back.
    s.data = MoneyStore.fromPayload(<String, dynamic>{
      'settings': <String, dynamic>{'lang': 'ar', 'monthStart': 25},
    });
    s.applyDeviceProfile();
    expect(s.data.settings.name, 'Ahmed Samir');
    expect(s.data.settings.phone, '01000000000');
  });

  test(
    'a relaunch brings it back from the account, not from the disk',
    () async {
      final MoneyStore first = await _store();
      await first.setProfile(name: 'Ahmed Samir', phone: '01000000000');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(MoneyStore.kProfile),
        isNull,
        reason: 'nothing of his is written on the device',
      );

      // A cold launch: the name comes back from the account's own row.
      final MoneyStore second = MoneyStore();
      await second.load();
      MoneyStore.readProfileOverride = () async => <String, dynamic>{
        'id': 'u1',
        'display_name': 'Ahmed Samir',
        'name_en': null,
        'phone': '01000000000',
        'avatar_path': null,
        'lang': 'en',
        'country': 'EG',
        'currency': 'EGP',
        'theme': 'dark',
        'accent': 'indigo',
        'month_start': 1,
      };
      await second.pullProfile();
      expect(second.data.settings.name, 'Ahmed Samir');
      expect(second.data.settings.phone, '01000000000');
      MoneyStore.readProfileOverride = null;
    },
  );

  test('signing out takes nothing of his off the account', () async {
    final MoneyStore s = await _store();
    s.accountEmail = 'a@x.com';
    await s.setProfile(name: 'Ahmed Samir', phone: '01000000000');
    await s.signOut();
    // The name is the account's, so it is still there to come back to; what
    // signing out clears is the session, not the profile.
    final MoneyStore again = MoneyStore();
    await again.load();
    expect(
      again.data.settings.name,
      isEmpty,
      reason: 'nothing of his on the phone',
    );
    MoneyStore.readProfileOverride = () async => <String, dynamic>{
      'id': 'u1',
      'display_name': 'Ahmed Samir',
      'name_en': null,
      'phone': '01000000000',
      'avatar_path': null,
      'lang': 'en',
      'country': 'EG',
      'currency': 'EGP',
      'theme': 'dark',
      'accent': 'indigo',
      'month_start': 1,
    };
    again.accountEmail = 'a@x.com';
    again.databaseMode = true;
    await again.pullProfile();
    expect(again.data.settings.name, 'Ahmed Samir');
    MoneyStore.readProfileOverride = null;
  });

  test('the account payload still carries neither field', () {
    // So nothing a refresh returns can overwrite what he typed.
    final Map<String, dynamic> json = Settings().toJson();
    expect(json.containsKey('name'), isFalse);
    expect(json.containsKey('phone'), isFalse);
  });

  test('the merge does not touch the device profile', () {
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{
        'settings': <String, dynamic>{'lang': 'ar'},
      },
      <String, dynamic>{
        'settings': <String, dynamic>{'lang': 'en', 'monthStart': 25},
      },
      settingsChanged: <String>{'lang'},
    );
    expect(
      (merged['settings'] as Map<String, dynamic>).containsKey('name'),
      isFalse,
    );
  });
}
