// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

const bool kCsvDownloadSupported = true;
const bool kCsvCanOpen = false;

/// Hands the CSV to the browser's own download and returns a marker path. A
/// browser cannot say whether the save finished, so the dialog that follows
/// says the file was handed over rather than claiming where it landed.
Future<String> saveCsv(String filename, String content) async {
  final html.Blob blob = html.Blob(<Object>[content], 'text/csv;charset=utf-8');
  final String url = html.Url.createObjectUrlFromBlob(blob);
  final html.AnchorElement a = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body!.children.add(a);
  a.click();
  a.remove();
  Future<void>.delayed(const Duration(seconds: 30), () => html.Url.revokeObjectUrl(url));
  return filename;
}

Future<String> shareCsv(String path) async => 'unavailable';

Future<bool> openCsv(String path) async => false;
