/// The lock and the notification have to agree.
///
/// The automation notice now carries the amount and the account on each line,
/// which is what he asked for. The app also has a passcode. Both the phone-side
/// notice and the one posted from the app decide what to show on a locked
/// screen by reading this record, so the shape of the record is the contract.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/applock.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a set passcode is recorded in the shape the notice looks for', () async {
    final AppLock lock = AppLock();
    await lock.setPasscode('1234');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(AppLock.kKey) ?? '';
    // Both readers - the Kotlin notice and the Dart one - look for exactly
    // this, so a change to the stored shape would silently put the amounts
    // back on a locked screen.
    expect(raw, contains('"on":true'));
    expect(raw, isNot(contains('1234')), reason: 'never the passcode itself');
  });

  test('a disabled lock says so', () async {
    final AppLock lock = AppLock();
    await lock.setPasscode('1234');
    await lock.disable();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(AppLock.kKey) ?? '';
    expect(raw, isNot(contains('"on":true')));
  });
}
