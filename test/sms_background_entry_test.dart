/// The background entrypoint is the one file nothing else imports.
///
/// It is started by the phone's receiver, not by `main()`, so no screen and no
/// other test reaches it. A mistake in it compiles clean everywhere else and
/// fails only on the phone, at the moment a message arrives - which is exactly
/// what happened. Importing it here makes the compiler check it with the rest.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/sms_background.dart';

void main() {
  test('the entrypoint exists and is a function the engine can call', () {
    expect(smsBackgroundMain, isA<Future<void> Function()>());
  });
}
