/// Choosing a backup file, on the phone or in the browser.
///
/// The phone's chooser is its own document picker, so a file saved in Downloads,
/// in Drive or received in a chat can be imported without pasting anything. A
/// browser has the input element instead, which gives the page the file's bytes
/// and nothing about where it came from; both answer with the same PickedText.
// Opening a file the app can read, on a phone and in a browser.
//
// The screen asks canPickText before it offers the button, so a platform that
// cannot open a chooser hides the control rather than showing one that fails.
import 'file_pick_io.dart' if (dart.library.html) 'file_pick_web.dart';

import 'picked_text.dart';

export 'picked_text.dart';

/// Whether this build can open a file chooser. Both can: the phone through its
/// own picker, the browser through an input element.
bool get canPickText => kCanPickText;

/// Opens the chooser and returns the file's text.
Future<PickedText> pickText() => pickTextFromDevice();
