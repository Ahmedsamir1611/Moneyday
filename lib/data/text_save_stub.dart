/// Saving the file is a browser thing in this build. On a phone the file can
/// still be copied, and the screen hides the download rather than offering a
/// button that does nothing.
const bool kTextSaveSupported = false;

String downloadText(String filename, String content) => filename;

/// No file system in this build.
Future<String> saveBytes(String filename, List<int> bytes) async => '';
