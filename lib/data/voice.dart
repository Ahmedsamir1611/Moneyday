/// Speaking an entry instead of typing it.
///
/// The phone's own recogniser does the listening: it is free, it needs no key
/// and no account, and it works in Arabic and English because the phone already
/// does. What this file owns is the part that must be predictable - what comes
/// back from a sentence like "خمسة وسبعين جنيه من بقالة" and which fields it is
/// allowed to touch.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

import '../i18n/latin_digits.dart';
import '../i18n/strings.dart';

import 'package:speech_to_text/speech_to_text.dart';

/// What one listening session produced.
class VoiceResult {
  const VoiceResult({
    this.text = '',
    this.error = '',
    this.cancelled = false,
    this.detail = '',
  });

  /// What the recogniser heard, as it heard it.
  final String text;

  /// Why there is no text, in words a screen can show. Empty when it worked.
  final String error;
  final bool cancelled;

  /// The phone's own words for what went wrong - the platform's error code,
  /// untouched. Our sentence says what to do about it; this says what actually
  /// happened, so a screenshot is a diagnosis instead of a guess.
  final String detail;

  bool get ok => text.trim().isNotEmpty;
}

/// What a spoken sentence gives an entry.
class VoiceFill {
  const VoiceFill({this.amount, this.merchant = '', this.heard = ''});

  /// The figure it heard, or null when there was none.
  final double? amount;

  /// The shop or person, when one could be told apart from the rest.
  final String merchant;

  /// The whole sentence, so a screen can show what it understood rather than
  /// only what it filled.
  final String heard;
}

/// Pull an amount and a merchant out of a spoken sentence.
///
/// Deliberately conservative: it fills what it is sure of and leaves the rest
/// alone. A wrong amount in his ledger is worse than an empty field he has to
/// type into, so a sentence with no recognisable figure returns no amount.
VoiceFill readSpokenEntry(String spoken) {
  final String text = spoken.trim();
  if (text.isEmpty) return const VoiceFill();

  final double? amount = spokenAmount(text);

  // The merchant is what follows the usual joining words, or what is left of
  // the sentence once the figure and the words around it are taken out.
  String merchant = '';
  final RegExp after = RegExp(
    r'(?:from|at|في|من|عند)\s+(.+)$',
    caseSensitive: false,
  );
  final RegExpMatch? m = after.firstMatch(text);
  if (m != null) {
    merchant = _clean(m.group(1) ?? '');
  } else {
    merchant = _clean(
      text
          .replaceAll(RegExp(r'[\d.,]+'), ' ')
          .replaceAll(
            RegExp(
              r'\b(egp|pounds?|جنيه|جنية|ج\.م|spent|paid|paid for|bought)\b',
              caseSensitive: false,
            ),
            ' ',
          ),
    );
  }
  return VoiceFill(amount: amount, merchant: merchant, heard: text);
}

/// Trims the noise a recogniser leaves: stray punctuation, doubled spaces, and
/// the filler words people start a sentence with.
String _clean(String s) {
  return s
      .replaceAll(RegExp(r'^(?:the|a|an|ال)'), '')
      .replaceAll(RegExp(r'[.,!؟?]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// One listening session, with the phone's recogniser.
///
/// Every way this can fail is named, because the first build's failure was
/// silent: the button went to listening and came back a second later with no
/// text and no reason. The permission was never in the manifest, so the
/// request was refused before any dialog, and the plugin's answer was thrown
/// away by a listener that had no onError.
class VoiceInput {
  static SpeechToText _speech = SpeechToText();

  /// The recogniser's own last word, kept verbatim.
  static String lastDetail = '';

  /// The recogniser's own words for why it stopped, kept for the caller.
  static String _why = '';

  /// What the plugin says when the language he is speaking is not one of the
  /// ones the phone has.
  static bool _isLanguage(String e) =>
      e.contains('language') || e.contains('not supported');

  /// The recogniser is one service on the phone, shared by every app. These are
  /// its own words for "not now": another app holds the microphone, the service
  /// is still working on the last request, or it has no connection for the
  /// online half of the transcription. Each is a different thing to tell him,
  /// and none of them is "the microphone is unavailable", which is what the one
  /// message said for all of them.
  /// The reason a recogniser's own words stand for. Public so a test can hold
  /// every string the plugin can send to its own cause.
  static String codeFor(String e) => _codeOf(e);

  static String _codeOf(String e) {
    final String w = e.toLowerCase();
    if (w.contains('busy') || w.contains('working')) return 'busy';
    if (w.contains('network')) return 'network';
    // The phone saying it has no recogniser is not the microphone. The plugin
    // reports it as "recognizerNotAvailable" when neither the online nor the
    // on-device recogniser answers, and that string used to fall through to the
    // generic message that blames the microphone.
    if (w.contains('recognizer') || w.contains('recognition')) {
      return 'no-recognizer';
    }
    if (w.contains('audio') || w.contains('microphone')) return 'audio';
    if (w.contains('insufficient') || w.contains('permission')) {
      return 'permission';
    }
    if (_isLanguage(w)) return 'no-language';
    return 'failed';
  }

  /// The phone's own answer about why listening cannot start: the permission it
  /// actually holds, whether the system offers us a recogniser, whether one is
  /// installed and visible at all, and whether an on-device one exists.
  ///
  /// Every failure used to be read off the plugin's error string, so a missing
  /// recogniser, a recogniser hidden by Android 11 package visibility and a
  /// refused microphone all came out as "the microphone is unavailable or not
  /// allowed". This asks the OS instead of reading tea leaves.
  static Future<Map<String, Object?>> Function()? testState;

  static Future<String> diagnose() async {
    if (kIsWeb) return 'no-recognizer';
    Map<String, Object?> raw;
    try {
      raw = testState != null
          ? await testState!()
          : (await _settings.invokeMapMethod<String, Object?>('voiceState') ??
                <String, Object?>{});
    } catch (_) {
      return 'unknown';
    }
    final bool permission = raw['permission'] == true;
    final bool available = raw['available'] == true;
    final bool onDevice = raw['onDevice'] == true;
    final int services = (raw['services'] as num?)?.toInt() ?? 0;
    if (!permission) return 'permission';
    if (available || onDevice) return 'ready';
    // A service is installed but the system will not offer it to this app: on
    // Android 11 and later that is package visibility, and it is this build's
    // problem, not his phone's and not the microphone's.
    if (services > 0) return 'hidden';
    return 'no-recognizer';
  }

  /// The reason to show when the recogniser would not start, from the OS's own
  /// answer. Only a phone that says a recogniser is there and allowed gets the
  /// generic sentence; a phone that cannot be asked at all is still a phone
  /// where the recogniser did not start, and the cause he can act on is the
  /// recogniser, not the microphone.
  static String startFailure(String diagnosis) {
    if (diagnosis == 'ready') return 'failed';
    if (diagnosis == 'unknown') return 'no-recognizer';
    return diagnosis;
  }

  /// The sentence for each reason, in the app's own language and in one place,
  /// so a cause can never quietly borrow another cause's words. Each one is
  /// different because each one is fixed differently.
  static String message(String code, MoneyStrings t, {String detail = ''}) {
    final String said = switch (code) {
      'permission' => t.voiceNoMic,
      'no-recognizer' => t.voiceNoRecognizer,
      'hidden' => t.voiceHidden,
      'no-language' => t.voiceNoLanguage,
      'busy' => t.voiceBusy,
      'network' => t.voiceNetwork,
      'audio' => t.voiceAudio,
      '' => t.voiceNothing,
      _ => t.voiceFailed,
    };
    // The phone's own words follow the sentence. Our words say what to do; this
    // says what happened, and without it a failure is a guess on both sides.
    return detail.trim().isEmpty ? said : '$said (${detail.trim()})';
  }

  static const MethodChannel _settings = MethodChannel('moneyday/notify');

  /// One line with the state of every check, so a screenshot of the message is
  /// a diagnosis and not a guess. Read from the OS, never inferred.
  static Future<String> diagnostic({String extra = ''}) async {
    Map<String, Object?> raw;
    try {
      raw = testState != null
          ? await testState!()
          : (await _settings.invokeMapMethod<String, Object?>('voiceState') ??
                <String, Object?>{});
    } catch (_) {
      raw = <String, Object?>{};
    }
    String b(String k) => raw[k] == true ? '1' : '0';
    final String n = '${(raw['services'] as num?)?.toInt() ?? 0}';
    final String err = extra.isEmpty ? (lastDetail.isEmpty ? '-' : lastDetail) : extra;
    return 'perm:${b('permission')} avail:${b('available')} '
        'ondev:${b('onDevice')} svc:$n err:$err';
  }

  /// Opens the phone's own page for speech-recognition languages, which is
  /// where the language he is missing is installed. False when the phone has
  /// no such page, so the screen can say so instead of doing nothing.
  static Future<bool> openLanguageSettings() async {
    if (kIsWeb) return false;
    try {
      return (await _settings.invokeMethod<bool>('openVoiceSettings')) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Stands in for the phone's recogniser when a test or a capture needs a
  /// sentence without a microphone. App code never sets it.
  static Future<VoiceResult> Function(
    String locale,
    void Function(String text) onPartial,
  )?
  testListener;

  /// Whether this phone can listen at all, asked the first time a screen needs
  /// it. False on web and on a phone with no recogniser installed.
  static Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      final String why = await diagnose();
      if (why == 'no-recognizer' || why == 'hidden') return false;
      return await _speech.initialize(
        onError: (SpeechRecognitionError e) => _why = e.errorMsg,
      );
    } catch (_) {
      return false;
    }
  }

  /// The locale the recogniser will actually accept: the one asked for when
  /// the phone lists it, otherwise another of the same language, and empty
  /// when the phone has none of that language at all.
  static Future<String> _localeFor(String wanted) async {
    final String w = wanted.replaceAll('-', '_').toLowerCase();
    final String lang = w.split('_').first;
    try {
      final List<LocaleName> all = await _speech.locales();
      if (all.isEmpty) return wanted;
      for (final LocaleName l in all) {
        if (l.localeId.toLowerCase() == w) return l.localeId;
      }
      for (final LocaleName l in all) {
        if (l.localeId.toLowerCase().split('_').first == lang) {
          return l.localeId;
        }
      }
      return '';
    } catch (_) {
      return wanted;
    }
  }

  /// Listen until the sentence ends, then hand back what was heard.
  ///
  /// [onPartial] is called with the text as it grows, so the screen can show
  /// the sentence being recognised instead of a spinner that says nothing.
  static Future<VoiceResult> listen({
    required String locale,
    void Function(String text)? onPartial,
  }) async {
    final Future<VoiceResult> Function(String, void Function(String))? stand =
        testListener;
    if (stand != null) return stand(locale, onPartial ?? (String _) {});
    try {
      _why = '';
      lastDetail = '';
      // A phone with no recognition service at all - or one Android keeps out
      // of this app's sight - is a different thing from a session that failed,
      // and it is worth one line of its own instead of starting a listener that
      // cannot work. This is the OS's own answer, asked before anything starts.
      final String before = await diagnose();
      if (before == 'no-recognizer' || before == 'hidden') {
        return VoiceResult(error: before, detail: 'voiceState:$before');
      }
      // Always through initialize: it is where the plugin's error handler is
      // registered, so a session that started earlier still reports its
      // refusals here instead of dropping them.
      bool ok = await _initialize();
      if (!ok) {
        // The singleton can be left unusable by a session another app killed.
        // One fresh instance, once, before telling him it cannot listen.
        try {
          _speech = SpeechToText();
        } catch (_) {}
        ok = await _initialize();
      }
      if (!ok) {
        // Never guess the cause here. The OS is asked, and its answer is what
        // he reads: a permission this app does not hold, a phone with no
        // recogniser, a recogniser the system keeps out of this app's sight, or
        // a recogniser that is there and simply refused to start.
        final String why = await diagnose();
        return VoiceResult(
          error: startFailure(why),
          detail: await diagnostic(
            extra: lastDetail.isEmpty ? 'init:false' : lastDetail,
          ),
        );
      }
      final String use = await _localeFor(locale);
      if (use.isEmpty) return const VoiceResult(error: 'no-language');
      VoiceResult? first = await _oneListen(use, onPartial, plain: false);
      // A recogniser that is there, is allowed, and still ends with nothing:
      // the configuration is the thing to doubt, not his phone. One retry with
      // the plainest one the API takes - device language, no partial results,
      // no timers of our own.
      if (first == null) {
        first = await _oneListen(use, onPartial, plain: true);
      }
      if (first != null) return first;
      return const VoiceResult(cancelled: true);
    } catch (e) {
      return const VoiceResult(error: 'failed');
    }
  }

  /// One session of listening. Returns null when the session ended without a
  /// word and without a reason, which is the case the caller retries.
  static Future<VoiceResult?> _oneListen(
    String locale,
    void Function(String text)? onPartial, {
    required bool plain,
  }) async {
    String heard = '';
    bool done = false;
    bool started = false;
    _why = '';
    await _speech.listen(
      // The plain retry takes the device's own language: a locale the service
      // does not have is rejected the same way a broken session is, and that
      // looks exactly like "it stopped before it started".
      localeId: plain ? null : locale,
      partialResults: !plain,
      listenFor: plain ? null : const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      onResult: (SpeechRecognitionResult r) {
        heard = r.recognizedWords;
        onPartial?.call(heard);
        if (r.finalResult) done = true;
      },
    );
    // The recogniser reports the end of the sentence through onResult; this
    // waits for it rather than cutting the person off mid-sentence. A session
    // is only "stopped" once it has actually reported that it started: the
    // plugin flips isListening a moment after listen() returns, and reading
    // that moment as the end is what ended his session before it began.
    final DateTime begin = DateTime.now();
    final DateTime deadline = begin.add(const Duration(seconds: 35));
    while (!done && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (_speech.isListening) started = true;
      if (_why.isNotEmpty) break;
      if (!started && DateTime.now().difference(begin).inMilliseconds < 1500) {
        continue;
      }
      if (!_speech.isListening) break;
    }
    // The reason is read BEFORE we stop. Calling stop() ourselves makes the
    // recogniser report error_client, and reading the reason after that turned
    // our own cancellation into "listening stopped before it started" - the
    // sentence he was seeing, with the real cause thrown away.
    final String reason = _why;
    try {
      await _speech.stop();
    } catch (_) {}
    // A reason beats an empty result: he needs to know whether the phone
    // refused the microphone, has no recogniser, or simply heard nothing.
    if (reason.isNotEmpty) {
      lastDetail = reason;
      // Silence is not a fault: the recogniser timed out or found nothing to
      // match, which is the same thing to him as saying nothing at all.
      final bool quiet =
          reason.contains('no_match') || reason.contains('speech_timeout');
      if (heard.trim().isEmpty && !quiet) {
        final String code = _codeOf(reason);
        // A refused microphone is a fact the OS can confirm, whatever the
        // recogniser chose to call it. Ask before naming it.
        if (code == 'audio' || code == 'failed') {
          final String why = await diagnose();
          if (why == 'permission') {
            return VoiceResult(error: 'permission', detail: reason);
          }
        }
        return VoiceResult(error: code, detail: reason);
      }
    }
    if (heard.trim().isEmpty) return null;
    return VoiceResult(text: heard.trim());
  }

  /// initialize(), with the plugin's own words kept when it refuses.
  static Future<bool> _initialize() async {
    try {
      return await _speech.initialize(
        onError: (SpeechRecognitionError e) {
          _why = e.errorMsg;
          lastDetail = e.errorMsg;
        },
        onStatus: (String s) {
          if (s == 'done' || s == 'notListening') return;
        },
      );
    } catch (e) {
      lastDetail = 'initialize threw: $e';
      return false;
    }
  }
}

/// The figure in a spoken sentence, or null when there is none to trust.
///
/// Spoken money does not look like a bank message: "spent 250 at Spinneys" has
/// no currency word at all, and "٢٥٠ جنيه" uses a word the SMS parser does not
/// know. So a number counts as the amount when it sits next to a currency word,
/// or when the sentence carries a money verb and one number - and never when it
/// is only a number, because "two coffees" is not 2 EGP.
double? spokenAmount(String text) {
  // A recogniser may hand back Arabic-Indic digits for an Arabic sentence.
  final String t = toLatinDigits(text);
  final RegExp number = RegExp(r'(\d[\d.,]*)');
  // The Arabic alternatives carry no \b: Dart's word boundary is ASCII, and an
  // Arabic letter is not a word character to it, so a boundary around one never
  // matches.
  final RegExp currency = RegExp(
    r'(\b(egp|le|pounds?)\b|جنيه|جنية|ج\.م)',
    caseSensitive: false,
  );
  final RegExp verb = RegExp(
    r'(\b(spent|paid|bought|cost)\b|صرفت|دفعت|اشتريت|اتكلفت)',
    caseSensitive: false,
  );
  final Match? m = number.firstMatch(t);
  if (m == null) return null;
  final String raw = (m.group(1) ?? '').replaceAll(',', '');
  final double? value = double.tryParse(raw);
  if (value == null || value <= 0) return null;
  final bool nearCurrency = currency.hasMatch(t);
  final bool hasVerb = verb.hasMatch(t);
  if (nearCurrency || hasVerb) return value;
  return null;
}

/// What a spoken sentence may change on a sheet that is already open.
///
/// It fills an empty field and leaves a field he has typed in alone: the
/// sentence is a shortcut, not a correction, and overwriting what he wrote
/// because he spoke afterwards would lose his own words.
class VoiceEdit {
  const VoiceEdit({this.amount, this.merchant});

  /// The amount text to put in the box, or null to leave it.
  final String? amount;
  final String? merchant;

  bool get anything => amount != null || merchant != null;
}

VoiceEdit voiceEditFor(
  VoiceFill fill, {
  required String amountText,
  required String merchantText,
}) {
  final String amount = amountText.trim();
  final String merchant = merchantText.trim();
  String? newAmount;
  String? newMerchant;
  if (fill.amount != null && amount.isEmpty) {
    final double v = fill.amount!;
    newAmount = v == v.roundToDouble()
        ? v.toStringAsFixed(0)
        : v.toStringAsFixed(2);
  }
  if (fill.merchant.isNotEmpty && merchant.isEmpty) {
    newMerchant = fill.merchant;
  }
  return VoiceEdit(amount: newAmount, merchant: newMerchant);
}
