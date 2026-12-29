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
    expect(kAppVersionLabelConst.contains('+'), isFalse);
    expect(kAppVersionLabelConst.trim(), kAppVersionLabelConst);
    // And it is the same version, not a second one typed by hand.
    expect(kAppVersionConst.startsWith(kAppVersionLabelConst), isTrue);
  });

  test('it is the version pubspec states', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final String version = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true)
        .firstMatch(pubspec)!
        .group(1)!;
    expect(kAppVersionConst, version, reason: 'tools/version.sh writes this file');
    expect(kAppVersionLabelConst, version.split('+').first);
  });
}
