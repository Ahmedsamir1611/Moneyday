/// The app's own backup: one file that the app reads back.
///
/// This is not a report and not a spreadsheet. It is everything the app knows,
/// written so that a later build can put it back exactly: the accounts with
/// their kind, currency, opening balance, credit limit and match keys, every
/// entry, the category tree, budgets, bills, goals and settings, and the version
/// of the format and of the app that wrote it.
///
/// One JSON file rather than a zip. A ledger is text: a year of entries is a few
/// hundred kilobytes, and a single readable file can be opened, checked and
/// mailed without a second tool. A zip would only save bytes and would hide the
/// contents from the person who wants to look.
///
/// A restore REPLACES the ledger rather than moving money into it. That matters
/// for the rule that no balance goes below zero: a backup is the ledger as it
/// was, so restoring it is not a movement and the rule does not apply. Nothing
/// here goes through the entry path.
library;

import 'dart:convert';

import 'models.dart';
import 'store.dart';
import 'version.dart';

/// The format this build writes. A file with a higher number is from a newer
/// app and is refused rather than half-restored.
const int kBackupVersion = 1;

/// What the file says it is, so a stray JSON file is not mistaken for a backup.
const String kBackupFormat = 'moneyday.backup';

/// The whole ledger as the backup file.
Map<String, dynamic> backupDoc(MoneyData d, {DateTime? now}) => <String, dynamic>{
      'format': kBackupFormat,
      'version': kBackupVersion,
      'written_by': kAppVersion,
      'written_at': (now ?? DateTime.now()).toIso8601String(),
      'settings': d.settings.toJson(),
      // The settings document carries the app's preferences; the profile - his
      // name, phone, address and whether the address is proven - lives on the
      // account. A backup that left it out would restore a ledger with no name
      // on it, so it travels here under its own key.
      'profile': <String, dynamic>{
        'name': d.settings.name,
        'name_en': d.settings.nameEn,
        'phone': d.settings.phone,
        'email': d.settings.email,
        'email_verified': d.settings.emailVerified,
      },
      'accounts': <Map<String, dynamic>>[
        for (final Account a in d.accounts) a.toJson(),
      ],
      'entries': <Map<String, dynamic>>[
        for (final Entry e in d.entries) e.toJson(),
      ],
      'categories': <Map<String, dynamic>>[
        for (final Category c in d.categories) c.toJson(),
      ],
      'budgets': d.budgets,
      'goals': <Map<String, dynamic>>[
        for (final Goal g in d.goals) g.toJson(),
      ],
      'bills': <Map<String, dynamic>>[
        for (final Bill b in d.bills) b.toJson(),
      ],
    };

/// The file as text, ready to be written out.
String backupJson(MoneyData d, {DateTime? now}) =>
    const JsonEncoder.withIndent('  ').convert(backupDoc(d, now: now));

/// Why a file could not be restored, in words a screen can show.
class BackupRefusal {
  const BackupRefusal(this.reason);

  /// 'not-a-backup', 'newer', or 'broken'.
  final String reason;
}

/// The result of reading a file: either the ledger it holds, or why not.
class BackupRead {
  const BackupRead({this.data, this.refusal, this.writtenBy = ''});

  final MoneyData? data;
  final BackupRefusal? refusal;

  /// The app version that wrote the file, for the screen to name.
  final String writtenBy;

  bool get ok => data != null && refusal == null;
}

/// Reads a backup file. Never throws: a file that is not one, one from a newer
/// app, and one that is damaged each come back as a refusal with a reason.
BackupRead readBackupJson(String text) {
  dynamic decoded;
  try {
    decoded = jsonDecode(text);
  } catch (_) {
    return const BackupRead(refusal: BackupRefusal('not-a-backup'));
  }
  if (decoded is! Map) {
    return const BackupRead(refusal: BackupRefusal('not-a-backup'));
  }
  final Map<String, dynamic> j = Map<String, dynamic>.from(decoded);
  if ('${j['format'] ?? ''}' != kBackupFormat) {
    return const BackupRead(refusal: BackupRefusal('not-a-backup'));
  }
  final int version = j['version'] is num ? (j['version'] as num).toInt() : 0;
  if (version > kBackupVersion) {
    // Half-restoring a file from a newer app would lose whatever this build
    // cannot read. Refusing is the only honest answer.
    return BackupRead(
      refusal: const BackupRefusal('newer'),
      writtenBy: '${j['written_by'] ?? ''}',
    );
  }
  for (final String key in <String>[
    'settings',
    'accounts',
    'entries',
    'categories',
  ]) {
    if (j[key] == null) {
      return const BackupRead(refusal: BackupRefusal('broken'));
    }
  }
  try {
    final MoneyData d = MoneyStore.fromPayload(j);
    final dynamic profile = j['profile'];
    if (profile is Map) {
      d.settings = d.settings.copyWith(
        name: '${profile['name'] ?? d.settings.name}',
        nameEn: '${profile['name_en'] ?? d.settings.nameEn}',
        phone: '${profile['phone'] ?? d.settings.phone}',
        email: '${profile['email'] ?? d.settings.email}',
        emailVerified: profile['email_verified'] == true,
      );
    }
    return BackupRead(data: d, writtenBy: '${j['written_by'] ?? ''}');
  } catch (_) {
    return const BackupRead(refusal: BackupRefusal('broken'));
  }
}
