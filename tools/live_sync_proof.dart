/// Two-install proof against the deployed account, using the same code the app
/// runs: sign in, write from one install, read from a second clean install, and
/// a stale write that has to merge and retry.
///
/// Run with: dart run tools/live_sync_proof.dart
import 'dart:convert';
import 'dart:io';

import 'package:moneyday/data/api.dart';
import 'package:moneyday/data/sync.dart';

/// The proof account, from the environment and never from this file.
///
/// A password in the tree is a password in every clone, every bundle handed
/// around, and every screenshot of a diff. This script only ever runs against a
/// throwaway account, and the address and the password for it are supplied when
/// it runs:
///
///     MONEYDAY_PROOF_EMAIL=... MONEYDAY_PROOF_PASSWORD=... \
///       dart run tools/live_sync_proof.dart
///
/// Empty means stop with a sentence, not a sign-in attempt with nothing in it.
final String kEmail = Platform.environment['MONEYDAY_PROOF_EMAIL'] ?? '';
final String kPassword = Platform.environment['MONEYDAY_PROOF_PASSWORD'] ?? '';

Map<String, dynamic> installALedger() => <String, dynamic>{
      'entries': <dynamic>[
        <String, dynamic>{'id': 9001, 'date': '2026-12-16', 'amount': 250.0, 'merchant': 'SPINNEYS', 'type': 'out'},
        <String, dynamic>{'id': 9002, 'date': '2026-12-16', 'amount': 1200.0, 'merchant': 'SALARY', 'type': 'in'},
      ],
      'accounts': <dynamic>[
        <String, dynamic>{'id': 'acc-hsbc', 'name': 'HSBC', 'kind': 'bank', 'opening': 5000},
      ],
      'budgets': <dynamic>[
        <String, dynamic>{'id': 'b-food', 'categoryId': 'food', 'amount': 3000},
      ],
      'categories': <dynamic>[
        <String, dynamic>{'id': 'food', 'name': 'Food'},
      ],
      'settings': <String, dynamic>{'currency': 'EGP'},
    };

Future<void> main() async {
  if (kEmail.isEmpty || kPassword.isEmpty) {
    print('Set MONEYDAY_PROOF_EMAIL and MONEYDAY_PROOF_PASSWORD first: '
        'this proof signs in to a throwaway account and its password is not '
        'kept in the repository.');
    exitCode = 64;
    return;
  }
  const MoneyApiClient api = MoneyApiClient();

  final SignInResult signIn = await api.login(kEmail, kPassword);
  if (signIn.token == null) {
    print('SIGN-IN FAILED: ${signIn.message}');
    return;
  }
  final String token = signIn.token!;
  print('signed in as ${signIn.email} (username ${signIn.username})');

  // Start from a clean account so the proof is not reading yesterday's rows.
  DataResult clean = await api.fetchData(token);
  if (!clean.ok) {
    print('READ FAILED: ${clean.message}');
    return;
  }
  DataResult wiped = await api.putData(token, base: clean.rev, data: <String, dynamic>{});
  print('clean start: rev ${clean.rev} -> ${wiped.rev} (${wiped.ok ? 'ok' : wiped.message})');

  // ---- Install A writes ----
  DataResult readA = await api.fetchData(token);
  final Map<String, dynamic> remoteA = decodePayload(readA.payload!['data'] as Map<String, dynamic>);
  final Map<String, dynamic> mergedA = mergePayload(installALedger(), remoteA);
  final Map<String, dynamic> encodedA = encodePayload(mergedA);
  print('install A sending keys: ${encodedA.keys.toList()}');
  final DataResult writeA = await api.putData(token, base: readA.rev, data: encodedA);
  print('install A write: rev ${readA.rev} -> ${writeA.rev} ok=${writeA.ok} ${writeA.message ?? ''}');
  if (!writeA.ok) return;

  // ---- What the account actually kept ----
  final DataResult stored = await api.fetchData(token);
  final Map<String, dynamic> raw = stored.payload!['data'] as Map<String, dynamic>;
  print('account kept ${raw.length} keys: ${raw.keys.toList()}');
  print('every value is a string: ${raw.values.every((dynamic v) => v is String)}');
  for (final MapEntry<String, dynamic> e in raw.entries) {
    final dynamic decoded = jsonDecode(e.value as String);
    final String shape = decoded is List ? 'list of ${decoded.length}' : decoded.runtimeType.toString();
    print('  ${e.key}: $shape');
  }

  // ---- Install B, fresh and empty, signs in ----
  final Map<String, dynamic> emptyB = <String, dynamic>{};
  final Map<String, dynamic> seenByB = mergePayload(emptyB, decodePayload(raw));
  final List<dynamic> bEntries = (seenByB['entries'] as List<dynamic>?) ?? <dynamic>[];
  final List<dynamic> bAccounts = (seenByB['accounts'] as List<dynamic>?) ?? <dynamic>[];
  final List<dynamic> bBudgets = (seenByB['budgets'] as List<dynamic>?) ?? <dynamic>[];
  print('install B sees: ${bEntries.length} entries, ${bAccounts.length} accounts, ${bBudgets.length} budgets');
  print('install B entry merchants: ${bEntries.map((dynamic r) => (r as Map<String, dynamic>)['merchant']).toList()}');

  // ---- Install B adds a row of its own ----
  final Map<String, dynamic> bLedger = <String, dynamic>{
    'entries': <dynamic>[
      <String, dynamic>{'id': 9100, 'date': '2026-12-16', 'amount': 75.0, 'merchant': 'UBER', 'type': 'out'},
    ],
  };
  final Map<String, dynamic> mergedB = mergePayload(bLedger, seenByB);
  final DataResult writeB = await api.putData(token, base: stored.rev, data: encodePayload(mergedB));
  print('install B write: rev ${stored.rev} -> ${writeB.rev} ok=${writeB.ok} ${writeB.message ?? ''}');

  // ---- Install A writes again holding a stale revision ----
  final DataResult staleWrite = await api.putData(token, base: readA.rev, data: encodedA);
  print('install A stale write: ok=${staleWrite.ok} conflict=${staleWrite.conflict} serverRev=${staleWrite.conflictRev}');
  if (staleWrite.conflict) {
    final Map<String, dynamic> retryMerged = mergePayload(
      mergePayload(installALedger(), decodePayload(staleWrite.conflictData!)),
      <String, dynamic>{},
    );
    final DataResult retried = await api.putData(token, base: staleWrite.conflictRev, data: encodePayload(retryMerged));
    print('install A retry: ok=${retried.ok} rev=${retried.rev} ${retried.message ?? ''}');
  }

  // ---- Final read: both installs' rows are there ----
  final DataResult finalRead = await api.fetchData(token);
  final Map<String, dynamic> end = decodePayload(finalRead.payload!['data'] as Map<String, dynamic>);
  final List<dynamic> endEntries = (end['entries'] as List<dynamic>?) ?? <dynamic>[];
  print('final rev ${finalRead.rev}: ${endEntries.length} entries: '
      '${endEntries.map((dynamic r) => '${(r as Map<String, dynamic>)['id']}:${r['merchant']}').toList()}');
  print('final keys: ${(finalRead.payload!['data'] as Map<String, dynamic>).keys.toList()}');
}
