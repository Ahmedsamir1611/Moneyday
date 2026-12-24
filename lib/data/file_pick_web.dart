/// The browser's file chooser.
///
/// A browser cannot be handed a path, but it can hand the page the file's
/// bytes: an input element the user picks into, and a reader that gives the
/// text back. That is enough for the backup and for the paste-free import the
/// phone already has.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:async';

import 'picked_text.dart';

const bool kCanPickText = true;

/// Opens the browser's chooser. Never throws: a cancel and an unreadable file
/// both come back as a result the screen can say out loud.
Future<PickedText> pickTextFromDevice() async {
  try {
    final html.FileUploadInputElement input = html.FileUploadInputElement()
      ..accept = '.json,application/json,text/plain'
      ..style.display = 'none';
    html.document.body!.children.add(input);
    final Completer<PickedText> done = Completer<PickedText>();
    input.onChange.listen((html.Event _) {
      final List<html.File>? files = input.files;
      if (files == null || files.isEmpty) {
        if (!done.isCompleted) done.complete(const PickedText(cancelled: true));
        return;
      }
      final html.File file = files.first;
      final html.FileReader reader = html.FileReader();
      reader.onLoadEnd.listen((html.Event __) {
        final Object? result = reader.result;
        final String text = result is String ? result : '';
        if (done.isCompleted) return;
        done.complete(
          text.isEmpty
              ? const PickedText(error: 'That file is empty.')
              : PickedText(name: file.name, text: text),
        );
      });
      reader.onError.listen((html.Event __) {
        if (!done.isCompleted) {
          done.complete(
            const PickedText(error: 'This browser could not read that file.'),
          );
        }
      });
      reader.readAsText(file);
    });
    input.click();
    final PickedText answer = await done.future;
    input.remove();
    return answer;
  } catch (e) {
    return PickedText(error: '$e');
  }
}
