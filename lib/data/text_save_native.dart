import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

const bool kTextSaveSupported = true;

/// A phone can open the saved file, a browser cannot, so the dialog only
/// offers what actually works where it is running.
const bool kTextCanOpen = true;

/// Writes the file into this app's own storage and returns its path, or an
/// empty string when the write failed. Nothing is claimed as saved until this
/// returns a path.
Future<String> saveText(String filename, String content) async {
  try {
    final Directory dir = await getApplicationDocumentsDirectory();
    final File file = File('${dir.path}/$filename');
    await file.writeAsString(content);
    return file.path;
  } catch (_) {
    return '';
  }
}

/// Writes bytes - a workbook is not text - and returns the path, or empty when
/// the write failed. Same rule as [saveText]: nothing is claimed until a path
/// comes back.
Future<String> saveBytes(String filename, List<int> bytes) async {
  try {
    final Directory dir = await getApplicationDocumentsDirectory();
    final File file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (_) {
    return '';
  }
}

/// Hands the saved file to the share sheet. Returns 'shared' when a target
/// took it, 'dismissed' when he closed the sheet without choosing.
Future<String> shareText(String path) async {
  final ShareResult result = await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(path)],
      fileNameOverrides: <String>[path.split('/').last],
    ),
  );
  if (result.status == ShareResultStatus.success) return 'shared';
  if (result.status == ShareResultStatus.dismissed) return 'dismissed';
  return 'unavailable';
}

/// Opens the saved file in whatever app can read a file.
Future<bool> openSavedFile(String path) async {
  final OpenResult r = await OpenFilex.open(path);
  return r.type == ResultType.done;
}
