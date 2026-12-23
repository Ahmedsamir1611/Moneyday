/// Why his voice button said "too many requests", proved in a harness.
///
/// The phone's speech service refuses to start a new session while it still
/// counts an earlier one as open, and the plugin only cancels while it still
/// believes it is listening: once its own flag has flipped, both stop() and
/// cancel() return without doing anything (speech_to_text 7.5.0, Android
/// plugin, stopListening()/cancelListening() both bail on isNotListening()).
///
/// So a session that ended on an error and was ended with stop() is never
/// abandoned, and every later listen is refused. The fake below is that
/// contract and nothing more: a session the service still counts, a plugin flag
/// that flips just after it reports the error, and stop() asking for a final
/// result instead of abandoning.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/voice.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

class _FakeSpeech extends SpeechToTextPlatform {
  /// The service's own count of open sessions: what refuses a new start.
  bool sessionOpen = false;

  /// The plugin's flag. stop() and cancel() are no-ops once it is false.
  bool pluginListening = false;

  int listens = 0;
  int cancels = 0;
  int stops = 0;

  /// What each attempt does, in order. 'error:CODE' fails with that code after
  /// a moment, 'text:WORDS' delivers a final result, 'silence' says nothing.
  final List<String> script = <String>[];

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> hasOnDeviceSupport({String? localeId}) async => false;

  @override
  Future<bool> initialize({
    debugLogging = false,
    List<SpeechConfigOption>? options,
  }) async => true;

  @override
  Future<List<dynamic>> locales() async => <dynamic>[
    LocaleName('en_US', 'English'),
    LocaleName('ar_EG', 'Arabic'),
  ];

  @override
  Future<bool> listen({
    String? localeId,
    partialResults = true,
    onDevice = false,
    int listenMode = 0,
    sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    listens++;
    if (sessionOpen) {
      // The service refuses a start while an earlier session is still counted.
      _error('error_too_many_requests');
      return true;
    }
    sessionOpen = true;
    pluginListening = true;
    onStatus?.call('listening');
    final String step = listens <= script.length ? script[listens - 1] : 'text:250';
    if (step == 'silence') {
      // The service stops listening on its own; the plugin flips its flag and
      // the session is left as the service had it.
      Timer(const Duration(milliseconds: 40), () {
        pluginListening = false;
        onStatus?.call('notListening');
      });
    } else if (step.startsWith('error:')) {
      Timer(const Duration(milliseconds: 40), () {
        _error(step.substring(6));
        // The plugin's flag flips just after the error, the same order as the
        // Android plugin's sendError() then notifyListening(false).
        Timer.run(() {
          pluginListening = false;
          onStatus?.call('notListening');
        });
      });
    } else {
      Timer(const Duration(milliseconds: 40), () {
        onTextRecognition?.call(
          jsonEncode(<String, Object?>{
            'alternates': <Object?>[
              <String, Object?>{
                'recognizedWords': step.substring(5),
                'confidence': 0.9,
              },
            ],
            // ResultType.finalResult
            'resultType': 2,
          }),
        );
        sessionOpen = false;
        pluginListening = false;
        onStatus?.call('done');
      });
    }
    return true;
  }

  void _error(String code) {
    onError?.call(
      jsonEncode(<String, Object?>{'errorMsg': code, 'permanent': true}),
    );
  }

  @override
  Future<void> stop() async {
    stops++;
    // The plugin's guard: nothing to stop once its flag is false.
    if (!pluginListening) return;
    // stop asks the service to finish and deliver a result. Until it does, the
    // session is still counted - which is the whole bug.
    pluginListening = false;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    if (!pluginListening) return;
    pluginListening = false;
    sessionOpen = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSpeech fake;
  setUp(() {
    fake = _FakeSpeech();
    SpeechToTextPlatform.instance = fake;
    VoiceInput.newSpeech = () => SpeechToText.withMethodChannel();
    VoiceInput.resetForTest();
    VoiceInput.testState = () async => <String, Object?>{
      'permission': true,
      'available': true,
      'onDevice': false,
      'services': 1,
    };
  });

  tearDown(() => VoiceInput.testState = null);

  test('a session ended with stop() is still counted, and the next listen is '
      'refused as too many requests', () async {
    final SpeechToText speech = SpeechToText();
    await speech.initialize();
    fake.script.addAll(<String>['error:error_client', 'text:250']);

    await speech.listen(onResult: (_) {});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await speech.stop();
    expect(fake.sessionOpen, isTrue, reason: 'stop() did not abandon it');

    await speech.listen(onResult: (_) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(speech.lastError?.errorMsg, 'error_too_many_requests');
  });

  test('VoiceInput abandons the session it gives up on, so the next listen is '
      'not refused', () async {
    fake.script.addAll(<String>[
      'error:error_no_match',
      'text:خمسة وسبعين جنيه',
      'text:ميتين جنيه',
    ]);

    final VoiceResult first = await VoiceInput.listen(locale: 'ar_EG');
    expect(fake.sessionOpen, isFalse, reason: 'the session was left counted');
    expect(fake.cancels, greaterThan(0));

    final VoiceResult second = await VoiceInput.listen(locale: 'ar_EG');
    expect(second.ok, isTrue, reason: 'first=${first.error}/${first.detail}');
    expect(second.text, contains('ميتين'));
  });

  test('a refusal that repeats waits, tries once more, and then says the '
      "phone's speech service is busy", () async {
    fake.script.addAll(<String>[
      'error:error_too_many_requests',
      'error:error_too_many_requests',
      'error:error_too_many_requests',
    ]);
    final Stopwatch clock = Stopwatch()..start();
    final VoiceResult r = await VoiceInput.listen(locale: 'ar_EG');
    clock.stop();

    expect(r.error, 'busy');
    expect(r.detail, contains('too_many'));
    expect(fake.listens, greaterThanOrEqualTo(2));
    expect(
      clock.elapsedMilliseconds,
      greaterThanOrEqualTo(1900),
      reason: 'it retried straight into the same refusal',
    );
  });
}
