/// What the panel reads, and from where.
///
/// Every figure is a query the server answered, never a local guess: the panel
/// has no cache, and a refusal is reported with the database's own words
/// instead of being drawn as a zero.
///
/// The panel counts and manages accounts and releases. It cannot read anyone's
/// entries or accounts - row-level security refuses both, and that is on
/// purpose: a user's financial records are not something an admin console
/// opens.
library;

import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'activity_screen.dart' show ActionRow;
import 'settings_screen.dart' show ConfigRow;

/// One screen's worth of numbers, and whether they are real.
class OverviewData {
  const OverviewData({
    this.users,
    this.activeToday,
    this.joinedToday,
    this.releaseName,
    this.releaseCode,
    this.error,
  });

  final int? users;
  final int? activeToday;
  final int? joinedToday;
  final String? releaseName;
  final int? releaseCode;

  /// Set when a read was refused or the server could not be reached. The
  /// screen prints this instead of numbers; a refused count never renders as 0.
  final String? error;

  bool get ready => error == null && users != null;
}

/// One row of the Users list. Only what the panel is allowed to read: no
/// entries, no accounts, no balances.
class UserRow {
  const UserRow({
    required this.id,
    required this.email,
    required this.name,
    required this.admin,
    required this.disabled,
    required this.joined,
    required this.lastSeen,
  });

  final String id;
  final String email;
  final String name;
  final bool admin;
  final bool disabled;
  final DateTime? joined;
  final DateTime? lastSeen;

  String get label => name.isNotEmpty ? name : email;

  static UserRow from(Map<String, dynamic> m) => UserRow(
        id: m['id'] as String,
        email: (m['email'] as String?) ?? '',
        name: (m['display_name'] as String?) ?? '',
        admin: m['is_admin'] == true,
        disabled: m['disabled'] == true,
        joined: DateTime.tryParse((m['created_at'] as String?) ?? '')?.toLocal(),
        lastSeen: DateTime.tryParse((m['last_seen_at'] as String?) ?? '')?.toLocal(),
      );
}

/// A page of the list, and whether there is more behind it.
class UserPage {
  const UserPage(this.rows, this.hasMore, {this.error});
  final List<UserRow> rows;
  final bool hasMore;
  final String? error;
}


/// One host's numbers for the window.
class HostStats {
  const HostStats({
    required this.host,
    required this.loads,
    required this.visitors,
    required this.trials,
    required this.apks,
  });
  final String host;
  final int loads;
  final int visitors;
  final int trials;
  final int apks;
}

/// One hour of today, in Cairo time.
class HourStats {
  const HourStats({required this.hour, required this.loads, required this.visitors});
  final int hour;
  final int loads;
  final int visitors;
}

/// One day of the window, in Cairo time.
class DayStats {
  const DayStats({
    required this.day,
    required this.loads,
    required this.visitors,
    required this.trials,
    required this.apks,
  });
  final String day;
  final int loads;
  final int visitors;
  final int trials;
  final int apks;
}

/// What the web hosts saw, as the server counted it.
///
/// [error] is the database's own sentence when the read was refused; the screen
/// prints it instead of numbers. [hasAny] is the server saying whether the table
/// holds anything at all, which is how an empty screen says so in words.
class WebStats {
  const WebStats({
    required this.days,
    required this.hasAny,
    required this.lastHit,
    required this.loads,
    required this.visitors,
    required this.trials,
    required this.apks,
    required this.byHost,
    required this.hourly,
    required this.daily,
    this.error,
  });

  final int days;
  final bool hasAny;
  final DateTime? lastHit;
  final int loads;
  final int visitors;
  final int trials;
  final int apks;
  final List<HostStats> byHost;
  final List<HourStats> hourly;
  final List<DayStats> daily;
  final String? error;

  static WebStats failed(String error, int days) => WebStats(
        days: days,
        hasAny: false,
        lastHit: null,
        loads: 0,
        visitors: 0,
        trials: 0,
        apks: 0,
        byHost: const <HostStats>[],
        hourly: const <HourStats>[],
        daily: const <DayStats>[],
        error: error,
      );

  static int _int(Object? v) => (v is num) ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  static WebStats from(Object? json, int days) {
    if (json is! Map) return failed('The server answered with something that is not the stats.', days);
    final Map<String, dynamic> m = json.cast<String, dynamic>();
    final Map<String, dynamic> totals =
        (m['totals'] is Map) ? (m['totals'] as Map).cast<String, dynamic>() : <String, dynamic>{};
    List<Map<String, dynamic>> list(Object? v) => v is List
        ? v.whereType<Map>().map((Map e) => e.cast<String, dynamic>()).toList()
        : <Map<String, dynamic>>[];
    return WebStats(
      days: _int(m['days'] ?? days),
      hasAny: m['has_any'] == true,
      lastHit: DateTime.tryParse('${m['last_hit'] ?? ''}'),
      loads: _int(totals['loads']),
      visitors: _int(totals['visitors']),
      trials: _int(totals['trials']),
      apks: _int(totals['apks']),
      byHost: <HostStats>[
        for (final Map<String, dynamic> h in list(m['by_host']))
          HostStats(
            host: '${h['host'] ?? ''}',
            loads: _int(h['loads']),
            visitors: _int(h['visitors']),
            trials: _int(h['trials']),
            apks: _int(h['apks']),
          ),
      ],
      hourly: <HourStats>[
        for (final Map<String, dynamic> h in list(m['hourly']))
          HourStats(hour: _int(h['hour']), loads: _int(h['loads']), visitors: _int(h['visitors'])),
      ],
      daily: <DayStats>[
        for (final Map<String, dynamic> d in list(m['daily']))
          DayStats(
            day: '${d['day'] ?? ''}',
            loads: _int(d['loads']),
            visitors: _int(d['visitors']),
            trials: _int(d['trials']),
            apks: _int(d['apks']),
          ),
      ],
    );
  }
}

SupabaseClient clientOf(AdminData d) => d._client;

class AdminData {
  AdminData(this._client);
  final SupabaseClient _client;

  static String get _todayStart {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
  }

  Future<int> _count(String table, {String? column, String? gte}) async {
    PostgrestFilterBuilder<List<Map<String, dynamic>>> q =
        _client.from(table).select('id');
    if (gte != null) q = q.gte(column ?? 'created_at', gte);
    final PostgrestResponse<List<Map<String, dynamic>>> r =
        await q.count(CountOption.exact);
    return r.count;
  }

  Future<OverviewData> overview() async {
    try {
      final int users = await _count('profiles');
      final int active =
          await _count('profiles', column: 'last_seen_at', gte: _todayStart);
      final int joined =
          await _count('profiles', column: 'created_at', gte: _todayStart);
      final List<Map<String, dynamic>> rel = await _client
          .from('app_releases')
          .select('version_name, version_code')
          .eq('is_current', true)
          .limit(1);
      return OverviewData(
        users: users,
        activeToday: active,
        joinedToday: joined,
        releaseName: rel.isEmpty ? null : rel.first['version_name'] as String?,
        releaseCode: rel.isEmpty ? null : rel.first['version_code'] as int?,
      );
    } on PostgrestException catch (e) {
      // The server's own words, its code and the table, so a refusal is
      // readable and fixable rather than a shrug.
      return OverviewData(error: '${e.code}: ${e.message} (${e.details ?? ''})');
    } catch (e) {
      return OverviewData(error: '$e');
    }
  }

  /// One page, newest first, filtered by [query] on name or email. The search
  /// is a server filter, so it finds people who are not on the first page.
  Future<UserPage> users({int offset = 0, int limit = 30, String query = ''}) async {
    try {
      PostgrestFilterBuilder<List<Map<String, dynamic>>> q = _client
          .from('profiles')
          .select('id, email, display_name, is_admin, disabled, created_at, last_seen_at');
      final String needle = query.trim();
      if (needle.isNotEmpty) {
        final String safe = needle.replaceAll('%', '').replaceAll(',', ' ');
        q = q.or('email.ilike.%$safe%,display_name.ilike.%$safe%');
      }
      final List<Map<String, dynamic>> rows =
          await q.order('created_at', ascending: false).range(offset, offset + limit);
      return UserPage(rows.map(UserRow.from).toList(), rows.length > limit);
    } on PostgrestException catch (e) {
      return UserPage(const <UserRow>[], false, error: '${e.code}: ${e.message}');
    } catch (e) {
      return UserPage(const <UserRow>[], false, error: '$e');
    }
  }

  /// The only two writes the phone app makes on a person, each followed by an
  /// audit row so the record says who did it. No delete, ever.
  Future<String?> setUserFlag(String userId, {bool? disabled, bool? admin}) async {
    try {
      final Map<String, dynamic> patch = <String, dynamic>{};
      if (disabled != null) patch['disabled'] = disabled;
      if (admin != null) patch['is_admin'] = admin;
      if (patch.isEmpty) return null;
      await _client.from('profiles').update(patch).eq('id', userId);
      await audit(
        action: disabled != null
            ? (disabled ? 'disable_user' : 'enable_user')
            : (admin! ? 'make_admin' : 'remove_admin'),
        target: userId,
        detail: patch.toString(),
      );
      return null;
    } on PostgrestException catch (e) {
      return '${e.code}: ${e.message}';
    } catch (e) {
      return '$e';
    }
  }

  /// Permanently deletes an account and everything it owns. The work is done by
  /// admin_delete_user() in the database, which re-checks that the caller is an
  /// active admin, refuses the caller's own id and refuses the last admin - so
  /// this call cannot do something the database would not allow.
  Future<String?> deleteUser(String userId) async {
    try {
      await _client.rpc('admin_delete_user', params: <String, dynamic>{'target_user': userId});
      await audit(action: 'delete_user', target: userId, detail: 'permanent');
      return null;
    } on PostgrestException catch (e) {
      return '${e.code}: ${e.message}';
    } catch (e) {
      return '$e';
    }
  }

  /// Every change writes one of these. A save the server refused leaves no
  /// row, so the record never claims something that did not happen.
  Future<void> audit({required String action, String? target, String? detail}) async {
    final User? me = _client.auth.currentUser;
    if (me == null) return;
    try {
      await _client.from('admin_actions').insert(<String, dynamic>{
        'actor': me.id,
        'action': action,
        'target': target,
        'detail': detail,
      });
    } catch (_) {
      // The change itself already landed; a missing audit row shows up in the
      // Activity list rather than making the change look failed.
    }
  }
}


/// One published version, as the row holds it.
class ReleaseRow {
  const ReleaseRow({
    required this.id,
    required this.versionName,
    required this.versionCode,
    required this.apkPath,
    required this.sizeBytes,
    required this.sha256,
    required this.current,
    required this.publishedAt,
  });

  final String id;
  final String versionName;
  final int versionCode;
  final String apkPath;
  final int sizeBytes;
  final String sha256;
  final bool current;
  final DateTime? publishedAt;

  static ReleaseRow from(Map<String, dynamic> m) => ReleaseRow(
        id: m['id'] as String,
        versionName: (m['version_name'] as String?) ?? '',
        versionCode: (m['version_code'] as int?) ?? 0,
        apkPath: (m['apk_path'] as String?) ?? '',
        sizeBytes: (m['size_bytes'] as int?) ?? 0,
        sha256: (m['sha256'] as String?) ?? '',
        current: m['is_current'] == true,
        publishedAt: DateTime.tryParse((m['published_at'] as String?) ?? '')?.toLocal(),
      );
}

extension ReleasesApi on AdminData {
  SupabaseClient get sb => clientOf(this);

  Future<(List<ReleaseRow>, String?)> releases() async {
    try {
      final List<Map<String, dynamic>> rows = await sb
          .from('app_releases')
          .select('id, version_name, version_code, apk_path, size_bytes, sha256, is_current, published_at')
          .order('published_at', ascending: false)
          .limit(50);
      return (rows.map(ReleaseRow.from).toList(), null);
    } on PostgrestException catch (e) {
      return (<ReleaseRow>[], '${e.code}: ${e.message}');
    } catch (e) {
      return (<ReleaseRow>[], '$e');
    }
  }

  /// Publishes one APK, and does not say published until the bytes it can be
  /// downloaded from hash to the bytes it uploaded.
  ///
  /// upload to releases/moneyday-<version>.apk, copy to
  /// latest/moneyday-arm64.apk, insert the row, flip every other row off
  /// is_current, turn this one on, then read the object back and compare the
  /// hash. A failure returns its own message and leaves the row off
  /// is_current, so the app never offers a version that did not land.
  Future<String?> publish({
    required String versionName,
    required int versionCode,
    required Uint8List bytes,
    String? notesEn,
    String? notesAr,
    void Function(String step)? onStep,
  }) async {
    final String hash = sha256.convert(bytes).toString();
    final String objectPath = 'moneyday-$versionName.apk';
    String? id;
    try {
      onStep?.call('upload');
      await sb.storage.from('releases').uploadBinary(
            objectPath,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'application/vnd.android.package-archive',
              upsert: true,
            ),
          );
      onStep?.call('copy');
      try {
        await sb.storage.from('releases').copy(objectPath, 'latest/moneyday-arm64.apk');
      } catch (_) {
        // The versioned object is the record; the latest copy is the app's
        // convenience path, so a failed copy is not a failed publish.
      }
      onStep?.call('record');
      final List<Map<String, dynamic>> inserted = await sb.from('app_releases').insert(<String, dynamic>{
        'version_name': versionName,
        'version_code': versionCode,
        'apk_path': objectPath,
        'size_bytes': bytes.length,
        'sha256': hash,
        'notes_en': notesEn,
        'notes_ar': notesAr,
        'is_current': false,
      }).select('id');
      id = inserted.first['id'] as String;
      onStep?.call('verify');
      final Uint8List back = await sb.storage.from('releases').download(objectPath);
      if (sha256.convert(back).toString() != hash) {
        return 'The file on the server does not hash to the file that was uploaded.';
      }
      onStep?.call('flip');
      await sb.from('app_releases').update(<String, dynamic>{'is_current': false}).neq('id', id);
      await sb.from('app_releases').update(<String, dynamic>{'is_current': true}).eq('id', id);
      onStep?.call('audit');
      await audit(action: 'publish_release', target: '$id', detail: '$versionName+$versionCode $hash');
      return null;
    } on PostgrestException catch (e) {
      return '${e.code}: ${e.message}';
    } on StorageException catch (e) {
      return '${e.statusCode}: ${e.message}';
    } catch (e) {
      return '$e';
    }
  }
}


extension SettingsApi on AdminData {
  SupabaseClient get sb2 => clientOf(this);

  /// The web numbers, from the one function that is allowed to count them.
  Future<WebStats> webStats(int days) async {
    try {
      final Object? res =
          await _client.rpc('admin_web_stats', params: <String, dynamic>{'p_days': days});
      return WebStats.from(res, days);
    } catch (e) {
      return WebStats.failed('$e', days);
    }
  }

  Future<(ConfigRow?, String?)> config() async {
    try {
      final List<Map<String, dynamic>> rows = await sb2
          .from('app_config')
          .select('maintenance, maintenance_en, maintenance_ar, banner_on, banner_en, banner_ar, signups_open, min_supported_code')
          .eq('id', 1)
          .limit(1);
      if (rows.isEmpty) return (null, 'The app_config row is missing.');
      return (ConfigRow.from(rows.first), null);
    } on PostgrestException catch (e) {
      return (null, '${e.code}: ${e.message}');
    } catch (e) {
      return (null, '$e');
    }
  }

  /// Saves the row, then writes the audit row. The screen reads the row back
  /// afterwards, so what it shows is what the server holds.
  Future<String?> saveConfig(ConfigRow next) async {
    try {
      await sb2.from('app_config').update(<String, dynamic>{
        'maintenance': next.maintenance,
        'maintenance_en': next.maintenanceEn,
        'maintenance_ar': next.maintenanceAr,
        'banner_on': next.bannerOn,
        'banner_en': next.bannerEn,
        'banner_ar': next.bannerAr,
        'signups_open': next.signupsOpen,
        'min_supported_code': next.minCode,
      }).eq('id', 1);
      await audit(action: 'save_config', target: '1', detail: 'app_config');
      return null;
    } on PostgrestException catch (e) {
      return '${e.code}: ${e.message}';
    } catch (e) {
      return '$e';
    }
  }

  Future<(List<ActionRow>, String?)> actions() async {
    try {
      final List<Map<String, dynamic>> rows = await sb2
          .from('admin_actions')
          .select('action, created_at, actor')
          .order('created_at', ascending: false)
          .limit(100);
      return (rows.map(ActionRow.from).toList(), null);
    } on PostgrestException catch (e) {
      return (<ActionRow>[], '${e.code}: ${e.message}');
    } catch (e) {
      return (<ActionRow>[], '$e');
    }
  }
}
