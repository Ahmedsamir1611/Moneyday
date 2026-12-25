/// The account's database, and the one place the app learns where it is.
///
/// The publishable key is meant to be in a client: it identifies the project,
/// it does not authorise anything on its own. What a session may read and write
/// is decided by the row-level policies on the project, not by this file.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ledger.dart';
import 'remote.dart';
import 'session_storage.dart';
import 'supabase_remote.dart';
import 'sync_engine.dart';

const String kSupabaseUrl = 'https://kgzwyfjllqduttngwheh.supabase.co';
const String kSupabaseKey = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';

/// The one start, kept so a screen that needs the client can wait for it.
Future<void>? _starting;

/// Start the client once, before anything asks for a session.
///
/// It is deliberately tolerant: a device with no network still opens, and the
/// cache is what the screens read until a sync succeeds.
Future<void> startSupabase() {
  return _starting ??= _startSupabase();
}

Future<void> _startSupabase() async {
  try {
    await Supabase.initialize(
      url: kSupabaseUrl,
      anonKey: kSupabaseKey,
      // The session token goes into the phone's own lock, not into the plain
      // preferences file beside the ledger it protects.
      authOptions: FlutterAuthClientOptions(
        // The phone seals the token behind its own Keystore key. A browser has
        // no such key: there, sealing quietly stored nothing, so the session
        // that arrives on the OAuth return was gone by the time the page had
        // finished reloading and he landed back on the sign-in screen. On web
        // the plugin's own storage is used; on the phone nothing changes.
        localStorage: kIsWeb ? null : SealedSessionStorage(),
      ),
    );
  } catch (_) {
    // No client means no session, which means guest mode: the app still runs on
    // the device's own data rather than refusing to open.
  }
}

/// The signed-in user's id, or empty when there is no session.
String get supabaseUserId {
  try {
    return Supabase.instance.client.auth.currentUser?.id ?? '';
  } catch (_) {
    return '';
  }
}

/// The signed-in user's address, or empty when there is no session.
String get supabaseUserEmail {
  try {
    return Supabase.instance.client.auth.currentUser?.email ?? '';
  } catch (_) {
    return '';
  }
}

bool get hasSupabaseSession => supabaseUserId.isNotEmpty;

/// Whether the account's own record says the address is confirmed.
///
/// The badge is the server's to state, and on the account's database the server
/// that knows is Supabase. The old server's own record endpoint answered 401 to
/// every one of these accounts, so the badge stopped moving after sign-in.
bool get supabaseEmailVerified {
  try {
    return Supabase.instance.client.auth.currentUser?.emailConfirmedAt != null;
  } catch (_) {
    return false;
  }
}

/// The engine for the signed-in user, or null when nobody is signed in.
///
/// Null is the guest path and the whole point of returning it rather than
/// throwing: a guest's data never leaves the device, so there is nothing for an
/// engine to sync.
/// A test's stand-in for the account's database.
///
/// The background writer runs in a headless engine with no signed-in session,
/// and the path that has to be proved is the one that carries a row to the
/// account. Setting this makes that path testable without a session and
/// without a network. Nothing in the app sets it.
Remote? remoteForTest;

SyncEngine? buildEngine(Ledger ledger) {
  final Remote? test = remoteForTest;
  if (test != null) return SyncEngine(ledger: ledger, remote: test);
  if (!hasSupabaseSession) return null;
  try {
    return SyncEngine(
      ledger: ledger,
      remote: SupabaseRemote(Supabase.instance.client),
    );
  } catch (_) {
    return null;
  }
}

/// Whether the account's client is up, waiting for the start when it is still
/// running.
///
/// The start is fired at launch without being awaited so the app paints on the
/// cache. A screen that is about to sign in must not read the flag while that
/// start is still in flight: it would take the old path and fail against a
/// server that no longer answers. Waiting here settles it, and a start that
/// never finishes still ends on the device's own data rather than hanging.
Future<bool> supabaseReady() async {
  final Future<void>? start = _starting;
  if (start != null) {
    try {
      await start.timeout(const Duration(seconds: 8));
    } catch (_) {
      // Slow or failed start: the answer below decides, not this wait.
    }
  }
  try {
    Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}
