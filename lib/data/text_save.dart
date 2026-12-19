// Saving a file, on a phone and in a browser.
//
// The backup is the only thing the app writes out now. The screen asks whether
// a save exists on this platform before it offers the button, and it never
// claims a file was saved unless the save returned a path.
export 'text_save_native.dart' if (dart.library.html) 'text_save_web.dart';
