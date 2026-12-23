/// The lock is only real if the app turns it on.
///
/// `Secure.enabled` is off by default so a widget test that opens the store does
/// not wait on a platform channel its fake clock will never answer. That default
/// would silently ship an unencrypted ledger if the app forgot to switch it on,
/// so this reads the startup file and holds it to it.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the app switches the lock on before it opens the store', () {
    final String main = File('lib/main.dart').readAsStringSync();
    final int enable = main.indexOf('Secure.enable()');
    final int store = main.indexOf('runApp(');
    expect(enable, greaterThan(-1), reason: 'main never calls Secure.enable()');
    expect(store, greaterThan(enable),
        reason: 'the lock is switched on after the app has started');
    expect(main.contains("import 'data/secure.dart';"), isTrue);
  });
}
