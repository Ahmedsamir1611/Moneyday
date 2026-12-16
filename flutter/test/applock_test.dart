import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/applock.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('five wrong tries start a wait that survives a restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppLock lock = AppLock();
    await lock.load();
    await lock.setPasscode('123456');
    for (int i = 0; i < 4; i++) {
      expect(await lock.wrongTry(), 0, reason: 'four tries are still free');
    }
    final int wait = await lock.wrongTry();
    expect(wait, greaterThan(25));

    // A fresh launch reads the same wait back, which is the whole point.
    final AppLock again = AppLock();
    await again.load();
    expect(again.waitSeconds, greaterThan(20));
    expect(again.cooling, isTrue);
  });

  test('the right passcode clears the wait', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppLock lock = AppLock();
    await lock.load();
    await lock.setPasscode('123456');
    for (int i = 0; i < 5; i++) {
      await lock.wrongTry();
    }
    expect(lock.cooling, isTrue);
    expect(lock.verify('123456'), isTrue);
    await lock.rightTry();
    expect(lock.cooling, isFalse);
    final AppLock again = AppLock();
    await again.load();
    expect(again.cooling, isFalse);
  });

  test('turning the lock off forgets the tries', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppLock lock = AppLock();
    await lock.load();
    await lock.setPasscode('123456');
    for (int i = 0; i < 5; i++) {
      await lock.wrongTry();
    }
    await lock.disable();
    expect(lock.cooling, isFalse);
    final AppLock again = AppLock();
    await again.load();
    expect(again.on, isFalse);
    expect(again.cooling, isFalse);
  });
}
