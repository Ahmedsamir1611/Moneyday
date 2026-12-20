/// The version on a screen is the version a person reads.
///
/// `0.3.23+135`: the number after the plus is Android's versionCode. It orders
/// updates on a phone and it means nothing on a settings screen - he asked for
/// the number without it.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/version.dart';

void main() {
  test('the printed version has no build number', () {
    expect(kAppVersionLabel.contains('+'), isFalse);
    expect(kAppVersionLabel.trim(), kAppVersionLabel);
    // And it is the same version, not a second one typed by hand.
    expect(kAppVersion.startsWith(kAppVersionLabel), isTrue);
  });

  test('it is the version pubspec states', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final String version = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true)
        .firstMatch(pubspec)!
        .group(1)!;
    expect(kAppVersion, version, reason: 'tools/version.sh writes this file');
    expect(kAppVersionLabel, version.split('+').first);
  });
}
