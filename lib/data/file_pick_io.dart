/// The phone's file chooser, over the app's own channel.
library;

import 'package:flutter/services.dart';

import 'picked_text.dart';

const MethodChannel _files = MethodChannel('moneyday/files');

const bool kCanPickText = true;

/// Opens the chooser and returns the file's text. Never throws: a refusal, a
/// cancel and a provider that will not open the file all come back as a result
/// the screen can say out loud.
Future<PickedText> pickTextFromDevice() async {
  try {
    final Map<Object?, Object?>? answer = await _files
        .invokeMapMethod<Object?, Object?>('pickText');
    if (answer == null) {
      return const PickedText(error: 'The chooser gave no answer.');
    }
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
