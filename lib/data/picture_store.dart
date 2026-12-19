/// Every picture in the app, in the account's own folder in Storage.
///
/// One rule for all of them: the row keeps a path, the phone keeps a cache, and
/// the account is the copy that survives a reinstall. The kinds are the tables
/// that carry a picture - `entries`, `accounts`, `categories` - and each file
/// sits under the user's own id, so the bucket's policies cover all of them
/// with the same check on the first folder.
library;

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'remote.dart';
import 'supabase.dart';

/// The bucket every picture lives in. One bucket, a folder per kind, so the
/// policies are written once.
const String kPictureBucket = 'avatars';

/// Test seam: the account a picture belongs to.
String Function()? pictureUserIdOverride;
String get pictureUserId => pictureUserIdOverride?.call() ?? supabaseUserId;

Future<String> Function(String path, Uint8List bytes)? uploadPictureOverride;
Future<Uint8List?> Function(String path)? downloadPictureOverride;
Future<void> Function(String path)? deletePictureOverride;

/// Where one row's picture lives: `<kind>/<user_id>/<row_id>.jpg`.
String picturePathOf(String kind, String rowId, {String? userId}) {
  final String who = userId ?? pictureUserId;
  if (who.isEmpty || rowId.isEmpty) return '';
  return '$kind/$who/$rowId.jpg';
}

/// Whether a field holds a path on the account rather than a key on the phone.
bool isAccountPath(String field) => field.contains('/');

/// Sends a picture and returns the path the row should hold. Throws on a
/// refusal so the screen can say what the database said.
Future<String> uploadPictureAt(String path, Uint8List bytes) async {
  final Future<String> Function(String, Uint8List)? stand =
      uploadPictureOverride;
  if (stand != null) return stand(path, bytes);
  if (path.isEmpty) throw StateError('no account is signed in');
  try {
    await Supabase.instance.client.storage
        .from(kPictureBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
  } catch (e) {
    throw RemoteRejected('', _wordsOf(e));
  }
  return path;
}

/// The bytes behind a path, or null when the account does not hold one.
Future<Uint8List?> downloadPictureAt(String path) async {
  final Future<Uint8List?> Function(String)? stand = downloadPictureOverride;
  if (stand != null) return stand(path);
  if (path.isEmpty || !hasSupabaseSession) return null;
  try {
    return await Supabase.instance.client.storage
        .from(kPictureBucket)
        .download(path);
  } catch (_) {
    return null;
  }
}

/// Forgets a picture the account holds. A failure is not worth a screen: the
/// row that pointed at it is gone.
Future<void> deletePictureAt(String path) async {
  final Future<void> Function(String)? stand = deletePictureOverride;
  if (stand != null) return stand(path);
  if (path.isEmpty || !hasSupabaseSession) return;
  try {
    await Supabase.instance.client.storage.from(kPictureBucket).remove(<String>[
      path,
    ]);
  } catch (_) {}
}

/// The storage's own sentence, without its class name in front of it.
String _wordsOf(Object e) {
  final String text = e.toString();
  final int colon = text.indexOf(':');
  return colon < 0 || colon == text.length - 1
      ? text
      : text.substring(colon + 1).trim();
}

/// What to show him when a picture did not reach the account. Empty when the
/// failure has nothing worth saying.
String pictureRefusal(Object error) =>
    error is RemoteRejected ? error.message : '';
