/// The one self-started permission ask: it happens once, only when the phone
/// has not already allowed notifications, and never again after he answers.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/screens/reminder_ask.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('it asks on a first launch where notifications are off', () {
    expect(ReminderAsk.shouldAsk(asked: false, granted: false), isTrue);
  });

  test('it does not ask twice', () {
    expect(ReminderAsk.shouldAsk(asked: true, granted: false), isFalse);
  });

  test('it does not ask when notifications are already allowed', () {
    expect(ReminderAsk.shouldAsk(asked: false, granted: true), isFalse);
  });

  test('the answer is remembered across launches', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect(
      await ReminderAsk.seen(),
      isFalse,
      reason: 'a fresh install has not been asked',
    );
    await ReminderAsk.markSeen();
    expect(await ReminderAsk.seen(), isTrue);
    expect(
      ReminderAsk.shouldAsk(asked: await ReminderAsk.seen(), granted: false),
      isFalse,
    );
  });
}
