/// The Supabase adapter, written out so it does not have to be discovered.
///
/// This file is not part of the tested package (it imports `supabase_flutter`,
/// which the reference package does not depend on). Copy it into
/// `lib/data/supabase_remote.dart` in the app and add
/// `supabase_flutter: ^2` to pubspec.yaml.
///
/// It implements the six calls the engine makes. Nothing else in the app should
/// talk to Supabase directly: the engine is the only writer, and it is the thing
/// the 54 checks cover.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'ledger.dart';
import 'remote.dart';

class SupabaseRemote implements Remote {
  SupabaseRemote(this.client);

  final SupabaseClient client;

  /// Rows changed since a watermark, oldest first, paged.
  ///
  /// `updated_at` is set by a trigger, so it is always there to order by. The
  /// engine subtracts a minute from the watermark before calling this, which is
  /// why a row written by a slow transaction cannot be missed.
  @override
  Future<List<Row>> selectSince(
    String table,
    String sinceIso, {
    int limit = 500,
    String? sinceId,
  }) async {
    // Past the first page the cursor is a pair. A page that ends inside a
    // group of rows sharing one `updated_at` - an import writes hundreds in
    // one statement - must resume inside that group, not past it, or the rest
    // of the group is skipped and the watermark never comes back for it.
    // The tie-break needs a column that exists on the table. `budgets` is
    // keyed by its category and `bill_periods` by (bill, period): neither has
    // an `id`, and ordering by one there is an error, not a tie-break. Those
    // two are read past the stamp alone, as before, and they are small enough
    // (one row per category, one per bill per month) that a page boundary
    // inside one timestamp is not a case they can reach.
    final bool byId = sinceId != null;
    final filter = !byId
        ? client.from(table).select().gt('updated_at', sinceIso)
        : client.from(table).select().or(
            'updated_at.gt.$sinceIso,'
            'and(updated_at.eq.$sinceIso,id.gt.$sinceId)',
          );
    var query = filter.order('updated_at', ascending: true);
    if (byId) query = query.order('id', ascending: true);
    final List<Map<String, dynamic>> rows = await query.limit(limit);
    return <Row>[for (final Map<String, dynamic> r in rows) Row.from(r)];
  }

  /// One row by its identity, or null when the policy hides it.
  ///
  /// The filter is a map, not an id: a budget is named by its category and a
  /// bill period by its bill and month. `.match()` applies all of them as
  /// equality, which is the same statement PostgREST would build for an id.
  @override
  Future<Row?> selectOne(String table, Row match) async {
    final List<Map<String, dynamic>> rows = await client
        .from(table)
        .select()
        .match(match.cast<String, Object>())
        .limit(1);
    return rows.isEmpty ? null : Row.from(rows.first);
  }

  /// Insert, and return the row as stored (with its rev).
  ///
  /// A retried insert is recognised by its primary key: the database refuses the
  /// duplicate and this returns null, which the engine reads as "already there,
  /// and that is what we wanted".
  @override
  Future<Row?> insert(String table, Row row) async {
    try {
      final Map<String, dynamic> written = await client
          .from(table)
          .insert(row)
          .select()
          .single();
      return Row.from(written);
    } on PostgrestException catch (e) {
      if (e.code == '23505')
        return null; // duplicate key: the write already landed
      throw _fail(e);
    }
  }

  /// Update only if the row is still at [expectedRev].
  ///
  /// This is the whole anti-overwrite rule. The row is filtered by id and by the
  /// revision the device read; if another device wrote first, the filter matches
  /// nothing, `.select()` comes back empty, and the engine knows.
  @override
  Future<Row?> update(
    String table,
    Row match,
    Row patch,
    int expectedRev,
  ) async {
    try {
      final List<Map<String, dynamic>> written = await client
          .from(table)
          .update(patch)
          .match(match.cast<String, Object>())
          .eq('rev', expectedRev)
          .select();
      return written.isEmpty ? null : Row.from(written.first);
    } on PostgrestException catch (e) {
      throw _fail(e);
    }
  }

  /// Insert or update on a key. Used for a bill period, whose identity is the
  /// pair (bill_id, period), and for a budget, whose identity is the category.
  @override
  Future<Row?> upsert(String table, Row row, String onConflict) async {
    try {
      final Map<String, dynamic> written = await client
          .from(table)
          .upsert(row, onConflict: onConflict)
          .select()
          .single();
      return Row.from(written);
    } on PostgrestException catch (e) {
      throw _fail(e);
    }
  }

  /// The database's refusals, sorted into the two kinds the engine treats
  /// differently: retry later, or stop and tell the user.
  ///
  /// The sentence handed back is the database's own, with its code and whatever
  /// it named - a column, a constraint, a policy. The app's own paraphrase was
  /// worse than useless: "That change is not allowed on this account." named
  /// neither the table nor the rule, so a refused account read as a mystery and
  /// the row was never written.
  Object _fail(PostgrestException e) {
    final String code = (e.code ?? '').trim();
    final String said = <String>[
      e.message.trim(),
      if ('${e.details ?? ''}'.trim().isNotEmpty) '${e.details}'.trim(),
      if ('${e.hint ?? ''}'.trim().isNotEmpty) 'hint: ${e.hint}'.trim(),
    ].where((String x) => x.isNotEmpty).join(' · ');
    final String full = code.isEmpty ? said : '$said [$code]';
    switch (code) {
      // 42501 is the row-level policy or a missing grant refusing. It is not a
      // network problem and a retry will not fix it.
      case '42501':
        return RemoteRejected(code, full);
      // Foreign key and check constraint: the row does not fit the ledger.
      case '23503':
        return RemoteRejected(code, full);
      case '23514':
        return RemoteRejected(code, full);
      // A value the column cannot take - a legacy id in a uuid column, text in
      // a number - is not bad signal. Retrying it five times and then parking
      // the row told him the network was at fault when the row was the fault.
      case '22P02':
        return RemoteRejected(code, full);
      case '23502':
        return RemoteRejected(code, full);
      // The overdraft trigger's own two codes: MD001 for an account with no
      // balance, MD002 for a card with no credit left. The database will never
      // accept the movement, so this is a refusal and not bad signal; left to
      // the default it was retried five times over thirteen minutes and then
      // parked, which is a long wait for an answer that was already final.
      case 'MD001':
      case 'MD002':
        return RemoteRejected(code, full);
      // A column or a table that is not there is schema drift, not bad signal.
      case '42703':
        return RemoteRejected(code, full);
      case '42P01':
        return RemoteRejected(code, full);
      default:
        // Everything else - a timeout, a 5xx, a dropped connection - is worth
        // another try, so it stays in the outbox.
        return RemoteUnavailable(
          full.isEmpty ? 'The account did not answer.' : full,
        );
    }
  }
}

/// Sign-in, and the one row the app reads before anything else.
///
/// The profile row is created by the database when the user is created, so there
/// is no sign-up path here: the app signs in, and reads.
class Session {
  Session(this.client);

  final SupabaseClient client;

  Future<void> signIn(String email, String password) =>
      client.auth.signInWithPassword(email: email, password: password);

  Future<void> signOut() => client.auth.signOut();

  bool get signedIn => client.auth.currentSession != null;

  String get userId => client.auth.currentUser!.id;

  Future<Row> profile() async {
    final Map<String, dynamic> row = await client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();
    return Row.from(row);
  }

  /// Settings are columns: send only what changed. Two devices editing different
  /// settings never meet, and there is no whole-document write to get wrong.
  Future<Row> saveSettings(Row changed) async {
    if (changed.isEmpty) return <String, dynamic>{};
    // The row comes back so the caller can see what the database actually kept.
    // A trigger, a default or a cast can turn a write into something else, and
    // an update that reports success while the column stayed empty is how a
    // phone number looked saved and was not.
    final List<Map<String, dynamic>> written = await client
        .from('profiles')
        .update(changed)
        .eq('id', userId)
        .select();
    return written.isEmpty ? <String, dynamic>{} : Row.from(written.first);
  }
}
