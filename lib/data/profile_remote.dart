/// The account's own profile row.
///
/// The names and the picture's key are columns on `profiles`, the
/// same row the settings live on, and the row is made by the database when the
/// user is made. So there is nothing to insert here: the app reads its row on
/// the way in and writes the columns he changed.
///
/// This is the one place that speaks to the client for the profile. The store
/// calls it through a seam, so a test can prove the read and the write without
/// a network.
library;

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'coerce.dart' as coerce;
import 'ledger.dart';
import 'remote.dart';
import 'supabase.dart';
import 'supabase_remote.dart' as account;

/// The profile row as the database holds it, or null when there is no session
/// or no answer. A row a policy hides is also null: there is nothing to apply,
/// and the device's own copy stays.
Future<Row?> readAccountProfile() async {
  if (!hasSupabaseSession) return null;
  try {
    return await account.Session(Supabase.instance.client).profile();
  } catch (_) {
    return null;
  }
}

/// A column's name in words a screen can print.
String kProfileFieldOf(String column) {
  switch (column) {
    case 'display_name':
      return 'your name';
    case 'name_en':
      return 'your name in English';
    case 'avatar_path':
      return 'your picture';
    case 'month_start':
      return 'the month start';
    case 'automation_config':
      return 'the automation rules';
    default:
      return column.replaceAll('_', ' ');
  }
}

/// Writes the columns that changed, and only those: a device that changed the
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
    final Row kept = await account.Session(Supabase.instance.client)
        .saveSettings(patch);
    // What came back is compared with what was sent. A column the database did
    // not keep - overwritten by a trigger, cast away, silently dropped - is
    // reported here rather than discovered on the next launch, when the value
    // is simply gone.
    // Compared as values, not as text: `automation_config` is a jsonb object,
    // and a Map printed as text is never the same string twice, so a text
    // comparison called every automation save "not kept" when the database had
    // in fact kept it.
    final List<String> dropped = <String>[
      for (final MapEntry<String, dynamic> e in patch.entries)
        if (!_sameValue(e.value, kept[e.key])) e.key,
    ];
    // An update that matched no row comes back empty, with no error at all -
    // which is what a row-level policy that does not cover UPDATE looks like.
    // Empty is therefore a refusal, not a success: reading it as success is how
    // a profile looked saved and every column stayed as it was.
    if (kept.isEmpty) {
      throw RemoteRejected(
        'not-kept',
        'The account did not keep ${patch.keys.map(kProfileFieldOf).join(', ')}.',
      );
    }
    if (dropped.isNotEmpty) {
      throw RemoteRejected(
        'not-kept',
        'The account did not keep ${dropped.map(kProfileFieldOf).join(', ')}.',
      );
    }
  } on PostgrestException catch (e) {
    switch (e.code) {
      case '42501':
        // The database's own words, with its code: this is the refusal that
        // named nothing and cost a night of guessing.
        throw RemoteRejected(
          '42501',
          '${e.message}${e.details == null ? '' : ' · ${e.details}'} [42501]',
        );
      case '42703':
        throw RemoteRejected(
          '42703',
          'The database is missing a column this app expects.',
        );
      case '23502':
        throw RemoteRejected(
          '23502',
          'The account did not accept ${patch.keys.map(kProfileFieldOf).join(', ')}: '
              'it needs a value there.',
        );
      case '23514':
        throw RemoteRejected('23514', 'That change is not a valid value.');
      case '23505':
        throw RemoteRejected('23505', 'Another account already holds that.');
      case '22001':
        throw RemoteRejected('22001', 'That value is too long for the column.');
      case '22P02':
        throw RemoteRejected('22P02', 'That value does not fit the column.');
      default:
        throw RemoteUnavailable(e.message);
    }
  }
}

/// Whether what came back is what was sent. Public so a test can hold the rule
/// without a network.
bool sameProfileValue(Object? sent, Object? kept) => _sameValue(sent, kept);

/// Whether what came back is what was sent.
///
/// A scalar is compared as text (a numeric may arrive as a number or as a
/// string). An object or an array - the automation's rules - is compared as a
/// value with its keys in one order, because a Map's `toString` is not a
/// stable way to ask a question.
bool _sameValue(Object? sent, Object? kept) {
  if (sent is Map || sent is List || kept is Map || kept is List) {
    return jsonEncode(_ordered(sent)) == jsonEncode(_ordered(kept));
  }
  return coerce.text(sent).trim() == coerce.text(kept).trim();
}

Object? _ordered(Object? v) {
  if (v is Map) {
    final List<String> keys = <String>[for (final Object? k in v.keys) '$k']
      ..sort();
    return <String, Object?>{
      for (final String k in keys)
        k: _ordered(v[k] ?? v[k.replaceAll(' ', '')]),
    };
  }
  if (v is List) return <Object?>[for (final Object? e in v) _ordered(e)];
  return v;
}
