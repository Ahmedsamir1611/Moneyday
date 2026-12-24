/// What came back from a file chooser, on either platform.
///
/// It lives on its own so the phone's chooser and the browser's can both answer
/// with it without importing each other.
library;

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
