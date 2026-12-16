#!/usr/bin/env bash
# Writes the app version the build carries into lib/data/version.dart, straight
# from pubspec. Run before every build; nothing else may type this number.
set -eu
cd "$(dirname "$0")/.."
V=$(awk '/^version:/{print $2; exit}' pubspec.yaml)
cat > lib/data/version.dart <<EOF
// Generated from pubspec.yaml by tools/version.sh. Do not edit by hand.

/// The version this build carries, as pubspec states it.
const String kAppVersion = '$V';
EOF
echo "version: $V"
