/// The pictures on the screen, in memory and nowhere else.
///
/// A picture is a file on the account and nothing on the phone: the bytes are
/// held here only while the app is open, for the rows that are actually drawn,
/// and they are dropped when another account opens or the app closes. A launch
/// fetches what it draws, and only what it draws.
library;

import 'dart:typed_data';

/// How many pictures are held at once. A list screen draws a handful of rows;
/// keeping the last few hundred images in memory would cost more than the
/// downloads it saves.
const int kPictureCacheSize = 60;

final Map<String, Uint8List> _held = <String, Uint8List>{};

/// The bytes already fetched for a path, or null when this phone has not drawn
/// it since the app opened.
Uint8List? cachedPicture(String path) => _held[path];

/// Keeps the bytes for a path, dropping the oldest when the cache is full.
void rememberPicture(String path, Uint8List bytes) {
  if (path.isEmpty || bytes.isEmpty) return;
  _held.remove(path);
  _held[path] = bytes;
  while (_held.length > kPictureCacheSize) {
    _held.remove(_held.keys.first);
  }
}

/// Forgets everything: another account, or a sign-out, must not find the last
/// one's pictures in memory.
void clearPictureCache() => _held.clear();

/// How many pictures are held, so a test can prove the cache empties.
int get pictureCacheLength => _held.length;
