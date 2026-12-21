/// Pictures that belong to something in the ledger without living in it.
///
/// The web app keeps a receipt the same way: the picture is shrunk, sent to a
/// store under a random key, and the ledger only ever holds the key. This is
/// that store on the phone - one JPEG per key in the app's own folder, so his
/// document never grows by an image and a document written here still reads in
/// his web version.
///
/// The phone shrinks the picture before it is ever held: 1200 pixels on the
/// longest side, JPEG, the same limit the web applies. Doing it in native code
/// keeps the app free of plugins, which it has been so far.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'picture_cache.dart';
import 'picture_store.dart';

/// What came back from the phone's picture chooser.
class PickedPicture {
  const PickedPicture({
    this.key = '',
    this.width = 0,
    this.height = 0,
    this.bytes = 0,
    this.error = '',
    this.cancelled = false,
  });

  /// The key the picture was stored under. Empty when nothing was stored.
  final String key;
  final int width;
  final int height;

  /// The size of the stored JPEG, so a screen can say what it cost.
  final int bytes;

  /// Why it failed, in words a screen can show. Empty when it worked.
  final String error;
  final bool cancelled;

  bool get ok => error.isEmpty && !cancelled && key.isNotEmpty;
}

const MethodChannel _files = MethodChannel('moneyday/files');

/// Which account's folder the pictures live in.
///
/// Every key in the store is a random name, and a key reaches a screen only
/// from the account's own rows - except the profile's, which the phone keeps
/// beside the session. So the folder is named for the account too: one
/// account's pictures are not in the folder another one reads.
String attachmentScope = 'local';

/// Points the store at the folder for the account whose document this phone
/// holds. Empty means the phone's own folder, where a guest and every picture
/// from before the store was split already live.
void setAttachmentScope(String scope) {
  attachmentScope = scope.isEmpty ? 'local' : scope;
}

/// The folder name for an account address: a hash of the address, so the
/// phone's own folder names do not spell out his email and a guest's pictures
/// stay in `local`.
String attachmentScopeFor(String address) {
  final String a = address.trim().toLowerCase();
  if (a.isEmpty) return 'local';
  int h1 = 0x811c9dc5;
  int h2 = 0x01000193;
  for (final int b in a.codeUnits) {
    h1 = ((h1 ^ b) * 0x01000193) & 0xFFFFFFFF;
    h2 = ((h2 + b) * 0x85ebca6b) & 0xFFFFFFFF;
  }
  return 'a${h1.toRadixString(16).padLeft(8, '0')}'
      '${h2.toRadixString(16).padLeft(8, '0')}';
}

/// Whether this build can open a picture chooser. A browser has no chooser that
/// hands the app a file's bytes, so the web build says so instead of offering a
/// control that cannot work.
bool get canPickPicture => !kIsWeb;

/// Opens the phone's picture chooser and stores what he picks. Never throws: a
/// cancel, a refusal and a file that will not decode all come back as a result
/// the screen can say out loud.
/// Stands in for the phone's chooser when a test or a capture needs a picture
/// without a gallery. App code never sets it.
Future<PickedPicture> Function()? pickPictureForTests;

Future<PickedPicture> pickPicture() async {
  final Future<PickedPicture> Function()? stand = pickPictureForTests;
  if (stand != null) return stand();
  if (kIsWeb) {
    return const PickedPicture(
      error: 'This build cannot open a picture chooser.',
    );
  }
  try {
    final Map<Object?, Object?>? answer = await _files
        .invokeMapMethod<Object?, Object?>('pickImage', <String, Object?>{
          'scope': attachmentScope,
        });
    if (answer == null)
      return const PickedPicture(error: 'The chooser gave no answer.');
    final Object? err = answer['error'];
    if (err is String && err.isNotEmpty) return PickedPicture(error: err);
    if (answer['cancelled'] == true)
      return const PickedPicture(cancelled: true);
    final Object? key = answer['key'];
    if (key is! String || key.isEmpty) {
      return const PickedPicture(error: 'The picture was not saved.');
    }
    return PickedPicture(
      key: key,
      width: (answer['w'] as num?)?.toInt() ?? 0,
      height: (answer['h'] as num?)?.toInt() ?? 0,
      bytes: (answer['bytes'] as num?)?.toInt() ?? 0,
    );
  } catch (e) {
    return PickedPicture(error: 'The picture chooser failed: $e');
  }
}

/// Stands in for the store when a test or a capture needs bytes without a
/// gallery. App code never sets it.
Future<Uint8List?> Function(String key)? readPictureForTests;

/// The stored bytes for a key, or null when there is nothing under it. A screen
/// that gets null draws the category's normal mark instead of an empty box.
Future<Uint8List?> readPicture(String key) async {
  final Future<Uint8List?> Function(String)? stand = readPictureForTests;
  if (stand != null) return stand(key);
  if (key.isEmpty) return null;
  // A field that holds a path on the account is read from memory while the app
  // is open and fetched from the account when it is not there. Nothing is
  // written to the disk: a closed app holds no picture at all.
  //
  // This branch is the whole of the web's picture reading: the bytes are on
  // the account, and a browser has the session to fetch them with. It used to
  // sit behind a `kIsWeb` early return, so every picture on the web - the
  // profile's included - came back as nothing.
  if (isAccountPath(key)) {
    final Uint8List? held = cachedPicture(key);
    if (held != null && held.isNotEmpty) return held;
    final Uint8List? bytes = await downloadPictureAt(key);
    if (bytes == null || bytes.isEmpty) return null;
    rememberPicture(key, bytes);
    return bytes;
  }
  // A phone's own file store, which a browser does not have. A picture that is
  // only on one device is not on the web, and that is said by returning null
  // rather than by a plugin call that cannot work.
  if (kIsWeb) return null;
  try {
    final Uint8List? bytes = await _files.invokeMethod<Uint8List>(
      'readAttachment',
      <String, Object?>{'key': key, 'scope': attachmentScope},
    );
    return bytes == null || bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

/// Stands in for the phone's gallery when a test opens a picture and saves it.
Future<String?> Function(Uint8List bytes)? savePictureForTests;

/// Puts a copy of a picture in the phone's own pictures.
///
/// Returns the sentence to show when it could not be saved, and null when it
/// was. A browser has no pictures folder, so it says so instead of pretending.
Future<String?> savePictureToDevice(Uint8List bytes) async {
  final Future<String?> Function(Uint8List)? stand = savePictureForTests;
  if (stand != null) return stand(bytes);
  if (kIsWeb) return 'This build cannot save to the device.';
  if (bytes.isEmpty) return 'The picture is empty.';
  try {
    final String? error = await _files.invokeMethod<String>(
      'saveImage',
      <String, Object?>{'bytes': bytes},
    );
    return error == null || error.isEmpty ? null : error;
  } catch (e) {
    return '$e';
  }
}

/// Forgets a picture. Returns whether the file is gone, so a screen can say so
/// rather than showing a removal that did not happen.
Future<bool> deletePicture(String key) async {
  if (key.isEmpty || kIsWeb) return false;
  try {
    final bool? gone = await _files.invokeMethod<bool>(
      'deleteAttachment',
      <String, Object?>{'key': key, 'scope': attachmentScope},
    );
    return gone ?? false;
  } catch (_) {
    return false;
  }
}
