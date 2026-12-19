/// Choosing a backup file from the phone.
///
/// The chooser is the phone's own document picker, so a file he saved in
/// Downloads, in Drive, or received in a chat can be imported without pasting
/// anything. A browser has no such chooser and no file system to read from, so
/// the web build reports that it is unavailable and the paste field stays.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// What came back from the chooser.
class PickedText {
  const PickedText({
    this.name = '',
    this.text = '',
    this.error = '',
    this.cancelled = false,
  });

  final String name;
  final String text;

  /// Why it failed, in words the screen can show. Empty when it worked.
  final String error;
  final bool cancelled;

  bool get ok => error.isEmpty && !cancelled && text.isNotEmpty;
}

const MethodChannel _files = MethodChannel('moneyday/files');

/// Whether this build can open a file chooser at all. A browser cannot: it has
/// no document chooser that hands the app a file's bytes, so the web build
/// offers the paste field instead.
bool get canPickText => !kIsWeb;

/// Opens the chooser and returns the file's text. Never throws: a refusal, a
/// cancel and a provider that will not open the file all come back as a result
/// the screen can say out loud.
Future<PickedText> pickText() async {
  if (kIsWeb)
    return const PickedText(error: 'This browser cannot open a file chooser.');
  try {
    final Map<Object?, Object?>? answer = await _files
        .invokeMapMethod<Object?, Object?>('pickText');
    if (answer == null)
      return const PickedText(error: 'The chooser gave no answer.');
    if (answer['cancelled'] == true) return const PickedText(cancelled: true);
    final String error = (answer['error'] as String?) ?? '';
    if (error.isNotEmpty) return PickedText(error: error);
    final String text = (answer['text'] as String?) ?? '';
    if (text.isEmpty) return const PickedText(error: 'That file is empty.');
    return PickedText(
      name: (answer['name'] as String?) ?? 'moneyday-backup.json',
      text: text,
    );
  } catch (e) {
    return PickedText(error: '$e');
  }
}
