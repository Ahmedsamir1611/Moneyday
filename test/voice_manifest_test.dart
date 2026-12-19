/// The phone's recogniser is only reachable if the app asks for the
/// microphone and names the service in its queries. The first build had
/// neither, so initialize() was refused before any dialog and the voice button
/// blinked and did nothing. This keeps the two lines where they have to be.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the manifest asks for the microphone', () {
    final String manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest.contains('android.permission.RECORD_AUDIO'), isTrue);
  });

  test('the manifest names the recognition service for Android 11+', () {
    final String manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest.contains('android.speech.RecognitionService'), isTrue);
  });
}
