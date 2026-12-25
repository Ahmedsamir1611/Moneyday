#!/usr/bin/env bash
# Writes the app version the build carries into lib/data/version.dart, straight
# from pubspec. Run before every build; nothing else may type this number.
set -eu
cd "$(dirname "$0")/.."
V=$(awk '/^version:/{print $2; exit}' pubspec.yaml)
# The number a person reads: everything before the '+'. The build number after
# it is Android's versionCode - it orders updates on a phone, and it means
# nothing on a settings screen.
L=$(printf '%s' "$V" | cut -d+ -f1)
cat > lib/data/version.dart <<'EOF'
// Generated from pubspec.yaml by tools/version.sh. Do not edit by hand.

import 'package:package_info_plus/package_info_plus.dart';

/// The version this build carried when it was compiled. It is the fallback,
/// not the truth: the truth is read from the installed package at startup, so
/// a constant can never drift from the manifest again. One build shipped with
/// the manifest at 0.3.83 and this string still at 0.3.82, and the app spent
/// every launch offering an update it had already installed.
const String kAppVersionConst = '__V__';

/// The same version without the build number.
const String kAppVersionLabelConst = '__L__';

/// What the app reports: the platform's answer once it has been read.
String appVersion = kAppVersionConst;
String appVersionLabel = kAppVersionLabelConst;

/// Read the version the package actually carries. Called once at startup,
/// before anything asks what version this is.
Future<void> loadPlatformVersion() async {
  try {
    final PackageInfo info = await PackageInfo.fromPlatform();
    final String name = info.version.trim();
    final String build = info.buildNumber.trim();
    if (name.isEmpty) return;
    appVersion = build.isEmpty ? name : '$name+$build';
    appVersionLabel = name;
  } catch (_) {
    // A platform that cannot answer keeps the compiled string, which is right
    // for that build.
  }
}
EOF
sed -i "s/__V__/$V/; s/__L__/$L/" lib/data/version.dart
echo "version: $V (shown as $L)"
