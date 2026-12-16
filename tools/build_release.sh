#!/usr/bin/env bash
# One build entry point, for a runner or for a person: the version string is
# regenerated from pubspec first, so a checkout can never ship a stale one.
# Needs bash, awk and a Flutter SDK with the Android toolchain (JDK 17 or
# newer, Android SDK with licences accepted, CMake and Ninja for the one
# package that carries native code).
set -eu
cd "$(dirname "$0")/.."
bash tools/version.sh
flutter pub get
exec flutter build apk --release --split-per-abi "$@"
