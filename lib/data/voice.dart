/// Speaking an entry instead of typing it.
///
/// The phone's own recogniser does the listening: it is free, it needs no key
/// and no account, and it works in Arabic and English because the phone already
/// does. What this file owns is the part that must be predictable - what comes
/// back from a sentence like "خمسة وسبعين جنيه من بقالة" and which fields it is
/// allowed to touch.
library;

import 'package:speech_to_text/speech_recognition_result.dart';

import '../i18n/latin_digits.dart';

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
class VoiceInput {
  static final SpeechToText _speech = SpeechToText();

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
      return await _speech.initialize();
    } catch (_) {
      return false;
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
      if (!_speech.isAvailable) {
        final bool ok = await _speech.initialize();
        if (!ok) {
          return const VoiceResult(error: 'unavailable');
        }
      }
      String heard = '';
      bool done = false;
      await _speech.listen(
        localeId: locale,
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
        if (!_speech.isListening && heard.isEmpty) break;
        if (!_speech.isListening && heard.isNotEmpty) break;
      }
      await _speech.stop();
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
