/// The account's own profile row.
///
/// The names, the phone and the picture's key are columns on `profiles`, the
/// same row the settings live on, and the row is made by the database when the
/// user is made. So there is nothing to insert here: the app reads its row on
/// the way in and writes the columns he changed.
///
/// This is the one place that speaks to the client for the profile. The store
/// calls it through a seam, so a test can prove the read and the write without
/// a network.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'ledger.dart';
import 'remote.dart';
import 'supabase.dart';
import 'supabase_remote.dart' as account;

/// The profile row as the database holds it, or null when there is no session
/// or no answer. A row a policy hides is also null: there is nothing to apply,
/// and the phone's own copy stays.
Future<Row?> readAccountProfile() async {
  if (!hasSupabaseSession) return null;
  try {
    return await account.Session(Supabase.instance.client).profile();
  } catch (_) {
    return null;
  }
}

/// Writes the columns that changed, and only those: a phone that changed the
/// theme cannot overwrite the name a second device just set.
///
/// A refusal is raised rather than swallowed, so the screen can print the
/// database's own words instead of a save that looks done.
Future<void> saveAccountProfile(Row patch) async {
  if (patch.isEmpty) return;
  if (!hasSupabaseSession) {
    throw RemoteUnavailable('No account is signed in.');
  }
  try {
    await account.Session(Supabase.instance.client).saveSettings(patch);
  } on PostgrestException catch (e) {
    switch (e.code) {
      case '42501':
        throw RemoteRejected(
          '42501',
          'That change is not allowed on this account.',
        );
      case '42703':
        throw RemoteRejected(
          '42703',
          'The database is missing a column this app expects.',
        );
      case '23502':
        throw RemoteRejected('23502', 'A required field is missing.');
      case '23514':
        throw RemoteRejected('23514', 'That change is not a valid value.');
      default:
        throw RemoteUnavailable(e.message);
    }
  }
}
