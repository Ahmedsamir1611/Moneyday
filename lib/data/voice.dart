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
  const VoiceResult({this.text = '', this.error = '', this.cancelled = false});

  /// What the recogniser heard, as it heard it.
  final String text;

  /// Why there is no text, in words a screen can show. Empty when it worked.
  final String error;
  final bool cancelled;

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
  static final SpeechToText _speech = SpeechToText();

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
  static String message(String code, MoneyStrings t) => switch (code) {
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

  static const MethodChannel _settings = MethodChannel('moneyday/notify');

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
    try {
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
      // Always through initialize: it is where the plugin's error handler is
      // registered, so a session that started earlier still reports its
      // refusals here instead of dropping them.
      final bool ok = await _speech.initialize(
        onError: (SpeechRecognitionError e) => _why = e.errorMsg,
      );
      if (!ok) {
        // Never guess the cause here. The OS is asked, and its answer is what
        // he reads: a permission this app does not hold, a phone with no
        // recogniser, a recogniser the system keeps out of this app's sight, or
        // a recogniser that is there and simply refused to start.
        return VoiceResult(error: startFailure(await diagnose()));
      }
      final String use = await _localeFor(locale);
      if (use.isEmpty) return const VoiceResult(error: 'no-language');
      String heard = '';
      bool done = false;
      await _speech.listen(
        localeId: use,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        onResult: (SpeechRecognitionResult r) {
          heard = r.recognizedWords;
          onPartial?.call(heard);
          if (r.finalResult) done = true;
        },
      );
      // The recogniser reports the end of the sentence through onResult; this
      // waits for it rather than cutting the person off mid-sentence.
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 35));
      while (!done && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        if (_why.isNotEmpty) break;
        if (!_speech.isListening && heard.isEmpty) break;
        if (!_speech.isListening && heard.isNotEmpty) break;
      }
      await _speech.stop();
      // A reason beats an empty result: he needs to know whether the phone
      // refused the microphone, has no recogniser, or simply heard nothing.
      if (_why.isNotEmpty) {
        // Silence is not a fault: the recogniser timed out or found nothing to
        // match, which is the same thing to him as saying nothing at all.
        final bool quiet =
            _why.contains('no_match') || _why.contains('speech_timeout');
        if (heard.trim().isEmpty && !quiet) {
          final String code = _codeOf(_why);
          // A refused microphone is a fact the OS can confirm, whatever the
          // recogniser chose to call it. Ask before naming it.
          if (code == 'audio' || code == 'failed') {
            final String why = await diagnose();
            if (why == 'permission') return const VoiceResult(error: 'permission');
          }
          return VoiceResult(error: code);
        }
      }
      if (heard.trim().isEmpty) {
        return const VoiceResult(cancelled: true);
      }
      return VoiceResult(text: heard.trim());
    } catch (e) {
      return const VoiceResult(error: 'failed');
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
