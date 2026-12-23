/// Every way listening can fail says its own thing.
///
/// He reported "The microphone is unavailable or not allowed" on a phone whose
/// microphone was granted and working. That sentence was the fallback for any
/// cause the app did not recognise, so a missing recogniser and a recogniser
/// hidden by Android 11 package visibility both came out as a microphone
/// problem. This pins each cause to its own words and its own diagnosis.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/voice.dart';
import 'package:moneyday/i18n/strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final MoneyStrings en = MoneyStrings('en');
  final MoneyStrings ar = MoneyStrings('ar');

  const List<String> codes = <String>[
    'permission',
    'no-recognizer',
    'hidden',
    'no-language',
    'busy',
    'network',
    'audio',
    '',
    'failed',
  ];

  test('each cause has its own sentence, in both languages', () {
    for (final MoneyStrings t in <MoneyStrings>[en, ar]) {
      final List<String> said = <String>[
        for (final String c in codes) VoiceInput.message(c, t),
      ];
      expect(said.where((String s) => s.trim().isEmpty), isEmpty);
      expect(
        said.toSet().length,
        codes.length,
        reason: 'two causes share one sentence: $said',
      );
    }
  });

  test('the microphone is never blamed for a cause that is not one', () {
    // The sentence he read. It must be gone from every cause but a refused
    // microphone, and the microphone cause has its own, actionable sentence.
    final String mic = en.voiceNoMic.toLowerCase();
    for (final String c in <String>[
      'no-recognizer',
      'hidden',
      'no-language',
      'network',
      '',
      'failed',
    ]) {
      final String said = VoiceInput.message(c, en).toLowerCase();
      expect(
        said.contains('microphone') || said.contains('mic '),
        isFalse,
        reason: '$c still blames the microphone: $said',
      );
      expect(said, isNot(mic));
    }
    // The one cause that may name the microphone and is not the permission:
    // the recogniser is busy, which is a different thing from unavailable.
    expect(en.voiceBusy.toLowerCase(), contains('busy'));
    expect(en.voiceBusy.toLowerCase(), isNot(contains('not allowed')));
    // Only two causes may name the microphone, and neither claims the other's
    // ground: a refused permission, and the recogniser's own audio error.
    expect(en.voiceNoMic.toLowerCase(), contains('microphone'));
    expect(en.voiceAudio.toLowerCase(), contains('microphone'));
    expect(
      en.voiceFailed.toLowerCase(),
      isNot(contains('microphone')),
      reason: 'the generic sentence must not name a cause',
    );
    expect(en.voiceNoRecognizer.toLowerCase(), contains('speech recognition'));
    expect(en.voiceHidden.toLowerCase(), contains('cannot reach'));
  });

  test('the phone is asked which cause it is, and the answer is read as it is',
      () async {
    Future<String> withState(Map<String, Object?> state) {
      VoiceInput.testState = () async => state;
      return VoiceInput.diagnose();
    }

    addTearDown(() => VoiceInput.testState = null);

    // The permission the app actually holds, before anything else.
    expect(
      await withState(<String, Object?>{
        'permission': false,
        'available': true,
        'services': 3,
        'onDevice': false,
      }),
      'permission',
    );
    // No recogniser installed on the phone at all.
    expect(
      await withState(<String, Object?>{
        'permission': true,
        'available': false,
        'services': 0,
        'onDevice': false,
      }),
      'no-recognizer',
    );
    // Installed, and the system will not offer it to this app: the build's
    // problem, not his phone's.
    expect(
      await withState(<String, Object?>{
        'permission': true,
        'available': false,
        'services': 2,
        'onDevice': false,
      }),
      'hidden',
    );
    // Only an on-device recogniser exists (Android 12 and later).
    expect(
      await withState(<String, Object?>{
        'permission': true,
        'available': false,
        'services': 1,
        'onDevice': true,
      }),
      'ready',
    );
    expect(
      await withState(<String, Object?>{
        'permission': true,
        'available': true,
        'services': 2,
        'onDevice': false,
      }),
      'ready',
    );
    // A native call that fails must still end in a cause he can act on, never
    // in the generic sentence.
    expect(VoiceInput.startFailure('unknown'), 'no-recognizer');
    expect(VoiceInput.startFailure('no-recognizer'), 'no-recognizer');
    expect(VoiceInput.startFailure('hidden'), 'hidden');
    expect(VoiceInput.startFailure('permission'), 'permission');
    expect(VoiceInput.startFailure('ready'), 'failed');
    expect(
      VoiceInput.message(VoiceInput.startFailure('unknown'), en),
      en.voiceNoRecognizer,
      reason: 'a failed native call must not fall back to the generic sentence',
    );
    // And the recogniser message says what to do, in one line.
    expect(en.voiceNoRecognizer.toLowerCase(), contains('add it'));
    expect(en.voiceNoRecognizer.toLowerCase(), contains('type the entry'));
    expect(ar.voiceNoRecognizer, contains('اكتب الحركة'));

    // The channel missing or throwing is its own answer, not a microphone.
    VoiceInput.testState = () async => throw StateError('no channel');
    expect(await VoiceInput.diagnose(), 'unknown');
    VoiceInput.testState = null;
  });

  test('a recogniser that is there and refused is not a microphone failure',
      () async {
    // The plugin's own word for "no recogniser answered", which used to fall
    // through to the generic sentence.
    expect(
      VoiceInput.codeFor('recognizerNotAvailable'),
      'no-recognizer',
    );
    expect(VoiceInput.codeFor('error_busy'), 'busy');
    expect(VoiceInput.codeFor('error_network'), 'network');
    expect(VoiceInput.codeFor('error_network_timeout'), 'network');
    expect(VoiceInput.codeFor('error_permission'), 'permission');
    expect(VoiceInput.codeFor('error_language_not_supported'), 'no-language');
    expect(VoiceInput.codeFor('error_audio_error'), 'audio');
    // An error the app does not know is not allowed to claim a cause.
    expect(VoiceInput.codeFor('error_client'), 'failed');
    expect(VoiceInput.codeFor('something_else'), 'failed');
  });

  test('the message carries the phone\'s own words, not only ours', () {
    final String said = VoiceInput.message('failed', en, detail: 'error_client');
    expect(said, contains(en.voiceFailed));
    expect(said, contains('error_client'),
        reason: 'a screenshot of the message is a diagnosis');
    // Nothing to add: no empty parentheses hanging off the sentence.
    expect(VoiceInput.message('failed', en), en.voiceFailed);
    final String arabic = VoiceInput.message('failed', ar, detail: 'error_client');
    expect(arabic, contains('error_client'));
    expect(arabic, contains(ar.voiceFailed));
  });

  test('the diagnostic line reports the state of every check', () async {
    VoiceInput.testState = () async => <String, Object?>{
      'permission': true,
      'available': false,
      'onDevice': true,
      'services': 1,
    };
    addTearDown(() => VoiceInput.testState = null);
    final String line = await VoiceInput.diagnostic(extra: 'init:false');
    expect(line, contains('perm:1'));
    expect(line, contains('avail:0'));
    expect(line, contains('ondev:1'));
    expect(line, contains('svc:1'));
    expect(line, contains('init:false'));
  });
}
