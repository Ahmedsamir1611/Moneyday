/// Saving the file is a browser thing in this build. On a phone the CSV can
/// still be copied, and the screen hides the download rather than offering a
/// button that does nothing.
const bool kCsvDownloadSupported = false;

String downloadCsv(String filename, String content) => filename;
