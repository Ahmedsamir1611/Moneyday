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
cat > lib/data/version.dart <<EOF
// Generated from pubspec.yaml by tools/version.sh. Do not edit by hand.

/// The version this build carries, as pubspec states it.
const String kAppVersion = '$V';

/// The same version without the build number: what a screen prints.
const String kAppVersionLabel = '$L';
EOF
echo "version: $V (shown as $L)"
