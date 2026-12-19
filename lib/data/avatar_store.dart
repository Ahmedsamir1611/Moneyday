/// His picture, where the account can see it.
///
/// The bytes live in Storage under the user's own id - `avatars/<user_id>/avatar.jpg`,
/// one file per account, replaced in place - and the row keeps that path in
/// `avatar_path`. The phone keeps its own copy only so the circle draws without
/// a network; the account is the copy that survives a reinstall.
///
/// The bucket is private, so a path is not a link: reading one back needs the
/// session, and the policies only allow the owner's own folder.
library;

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'picture_store.dart';
import 'remote.dart';
import 'supabase.dart';

const String kAvatarBucket = kPictureBucket;

/// Where one account's picture lives. Empty when nobody is signed in.
String avatarPathFor(String userId) =>
    userId.isEmpty ? '' : '$userId/avatar.jpg';

/// The bucket is the one every picture uses; the profile's file is the only
/// one that sits directly under the user's id.

/// The path for the account signed in now.
String get currentAvatarPath => avatarPathFor(supabaseUserId);

/// Test seams: a test proves the flow without a network.
Future<String> Function(Uint8List bytes)? uploadAvatarOverride;
Future<Uint8List?> Function(String path)? downloadAvatarOverride;
Future<void> Function(String path)? deleteAvatarOverride;

/// Sends the picture and returns the path the row should hold. Throws on a
/// refusal so the screen can say what the database said.
Future<String> uploadAvatar(Uint8List bytes) async {
  final Future<String> Function(Uint8List)? stand = uploadAvatarOverride;
  if (stand != null) return stand(bytes);
  final String path = currentAvatarPath;
  if (path.isEmpty) throw StateError('no account is signed in');
  try {
    await Supabase.instance.client.storage
        .from(kAvatarBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
  } catch (e) {
    // The storage's own words, so a picture that did not reach the account is
    // never shown as one that did.
    throw RemoteRejected('', _wordsOf(e));
  }
  return path;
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
String avatarRefusal(Object error) =>
    error is RemoteRejected ? error.message : '';

/// The bytes behind a path, or null when the account does not hold one.
Future<Uint8List?> downloadAvatar(String path) async {
  final Future<Uint8List?> Function(String)? stand = downloadAvatarOverride;
  if (stand != null) return stand(path);
  if (path.isEmpty || !hasSupabaseSession) return null;
  try {
    return await Supabase.instance.client.storage
        .from(kAvatarBucket)
        .download(path);
  } catch (_) {
    return null;
  }
}

/// Forgets the account's picture. A failure here is not worth a screen: the
/// row no longer points at it, so nothing shows it.
Future<void> deleteAvatar(String path) async {
  final Future<void> Function(String)? stand = deleteAvatarOverride;
  if (stand != null) return stand(path);
  if (path.isEmpty || !hasSupabaseSession) return;
  try {
    await Supabase.instance.client.storage.from(kAvatarBucket).remove(<String>[
      path,
    ]);
  } catch (_) {}
}
