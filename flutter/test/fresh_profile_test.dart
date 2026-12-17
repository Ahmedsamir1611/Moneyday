/// A brand-new account carries no name and no phone. The app used to start
/// every account with a real person's name and mobile number baked in, so a
/// stranger's Profile showed someone else's identity.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => MoneyStore.pushOverride = null);

  test('a fresh settings object has no name and no phone', () {
    final Settings s = Settings();
    expect(s.name, isEmpty);
    expect(s.phone, isEmpty);
  });

  test('a document with no name in it does not inherit one', () {
    final Settings s = Settings.fromJson(<String, dynamic>{'lang': 'ar'});
    expect(s.name, isEmpty);
    expect(s.phone, isEmpty);
    expect(s.lang, 'ar', reason: 'the rest of the settings still read');
  });

  test('a stored name and phone are kept exactly as they are', () {
    final Settings s = Settings.fromJson(<String, dynamic>{
      'name': 'Someone Real',
      'phone': '+20 100 000 0000',
    });
    expect(s.name, 'Someone Real');
    expect(s.phone, '+20 100 000 0000');
  });

  test('a new store starts empty and takes what he types', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token-for-tests',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    MoneyStore.pushOverride = () async => null;
    expect(s.data.settings.name, isEmpty);
    expect(s.data.settings.phone, isEmpty);
    await s.setProfile(name: 'New User', phone: '+201000000000');
    expect(s.data.settings.name, 'New User');
    expect(s.data.settings.phone, '+201000000000');
    expect(
      s.settingsChanged.contains('name'),
      isTrue,
      reason: 'a name he typed is his change and travels',
    );
  });
}
