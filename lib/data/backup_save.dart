import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// The rescue copies live here, beside nothing else, in the app's own files.
Future<Directory?> _dir() async {
  try {
    final Directory docs = await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${docs.path}/backups');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  } catch (_) {
    return null;
  }
}

/// Writes a rescue copy and proves it can be read back before reporting a path.
///
/// An empty return means the copy is not trustworthy: either the write failed
/// or what came back is not what went in. The caller must not clear anything on
/// the strength of a copy nobody has read.
Future<String> saveBackup(String name, String content) async {
  try {
    final Directory? dir = await _dir();
    if (dir == null) return '';
    final File file = File('${dir.path}/$name');
    await file.writeAsString(content, flush: true);
    if (!await file.exists()) return '';
    final String back = await file.readAsString();
    if (back != content) return '';
    return file.path;
  } catch (_) {
    return '';
  }
}

/// The rescue copies on this phone, newest first. Their names carry the time.
Future<List<String>> listBackups() async {
  try {
    final Directory? dir = await _dir();
    if (dir == null) return <String>[];
    final List<FileSystemEntity> all = await dir.list().toList();
    final List<String> files = <String>[
      for (final FileSystemEntity e in all)
        if (e is File && e.path.endsWith('.json')) e.path,
    ];
    files.sort((String a, String b) => b.compareTo(a));
    return files;
  } catch (_) {
    return <String>[];
  }
}

/// The text of one rescue copy, empty when it cannot be read.
Future<String> readBackup(String path) async {
  try {
    final File f = File(path);
    if (!await f.exists()) return '';
    return await f.readAsString();
  } catch (_) {
    return '';
  }
}
