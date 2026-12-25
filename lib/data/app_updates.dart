/// Updates that arrive from the admin panel, and the two rows it publishes.
///
/// The panel owns the truth: one `app_config` row and one current row in
/// `app_releases`. This file is the only place that reads them, and the only
/// place that decides whether the build on the phone is behind.
///
/// The install is the phone's own: the APK is downloaded into the app's cache,
/// its SHA-256 is compared with the one the panel published, its signing
/// certificate is compared with the certificate this app is installed with, and
/// only then is Android's installer handed the file. A build that skips any of
/// those three checks is a build that can install something else.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profile_remote.dart' as profile;
import 'version.dart';

/// The project the account lives on. The release objects sit under the public
/// `releases` bucket, and `latest/moneyday-arm64.apk` is the address the panel
/// keeps pointing at whatever it last published.
const String kSupabaseOrigin = 'https://kgzwyfjllqduttngwheh.supabase.co';
const String kReleaseApkUrl =
    '$kSupabaseOrigin/storage/v1/object/public/releases/latest/moneyday-arm64.apk';

/// The build on this phone, as pubspec states it. The number after '+' is the
/// versionCode Android orders updates by.
int get installedVersionCode {
  final int plus = appVersion.lastIndexOf('+');
  if (plus < 0) return 0;
  return int.tryParse(appVersion.substring(plus + 1)) ?? 0;
}

String get installedVersionName => appVersionLabel;

/// The two rows the panel publishes.
class AppConfig {
  const AppConfig({
    this.maintenance = false,
    this.maintenanceEn = '',
    this.maintenanceAr = '',
    this.bannerOn = false,
    this.bannerEn = '',
    this.bannerAr = '',
    this.signupsOpen = true,
    this.minSupportedCode = 0,
  });

  final bool maintenance;
  final String maintenanceEn;
  final String maintenanceAr;
  final bool bannerOn;
  final String bannerEn;
  final String bannerAr;
  final bool signupsOpen;
  final int minSupportedCode;

  String maintenanceText(bool ar) {
    final String text = ar ? maintenanceAr : maintenanceEn;
    return text.trim().isEmpty
        ? (ar ? 'التطبيق تحت الصيانة، جرّب تاني بعد شوية.' : 'Moneyday is under maintenance. Try again shortly.')
        : text;
  }

  String bannerText(bool ar) {
    final String text = ar ? bannerAr : bannerEn;
    return text.trim();
  }

  static AppConfig fromRow(Map<String, dynamic> r) => AppConfig(
        maintenance: r['maintenance'] == true,
        maintenanceEn: (r['maintenance_en'] as String?) ?? '',
        maintenanceAr: (r['maintenance_ar'] as String?) ?? '',
        bannerOn: r['banner_on'] == true,
        bannerEn: (r['banner_en'] as String?) ?? '',
        bannerAr: (r['banner_ar'] as String?) ?? '',
        signupsOpen: r['signups_open'] != false,
        minSupportedCode: (r['min_supported_code'] as num?)?.toInt() ?? 0,
      );
}

class AppRelease {
  const AppRelease({
    required this.versionName,
    required this.versionCode,
    required this.sha256,
    required this.sizeBytes,
    this.notesEn = '',
    this.notesAr = '',
    this.apkUrl = kReleaseApkUrl,
  });

  final String versionName;
  final int versionCode;
  final String sha256;
  final int sizeBytes;
  final String notesEn;
  final String notesAr;
  final String apkUrl;

  String notes(bool ar) {
    final String text = ar ? notesAr : notesEn;
    return text.trim().isEmpty ? (ar ? 'تحديث جديد.' : 'A new build.') : text;
  }

  static AppRelease? fromRow(Map<String, dynamic> r) {
    final int? code = (r['version_code'] as num?)?.toInt();
    final String sha = ((r['sha256'] as String?) ?? '').trim();
    if (code == null || sha.isEmpty) return null;
    return AppRelease(
      versionName: (r['version_name'] as String?) ?? '',
      versionCode: code,
      sha256: sha.toLowerCase(),
      sizeBytes: (r['size_bytes'] as num?)?.toInt() ?? 0,
      notesEn: (r['notes_en'] as String?) ?? '',
      notesAr: (r['notes_ar'] as String?) ?? '',
    );
  }
}

/// How a download ended. [installed] means Android's installer was opened with
/// the file; the phone decides what happens next, so this never claims the
/// update landed.
enum InstallOutcome { started, notAllowed, hashMismatch, signatureMismatch, network, refused, cancelled }

/// Lets the sheet's Cancel stop a download that is already running. The loop
/// checks it between chunks, closes the file and deletes it.
class UpdateCancel {
  bool cancelled = false;
  void cancel() => cancelled = true;
}

class InstallReport {
  const InstallReport(this.outcome, [this.detail = '']);
  final InstallOutcome outcome;
  final String detail;
  bool get ok => outcome == InstallOutcome.started;
}

/// The phone's side of the install, and the one fact only the phone knows: the
/// certificate this app was signed with.
class UpdatePlatform {
  static const MethodChannel _ch = MethodChannel('moneyday/update');

  static Future<String> device() async {
    if (kIsWeb) return 'web';
    try {
      return (await _ch.invokeMethod<String>('device')) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<String> installedSignature() async {
    if (kIsWeb) return '';
    try {
      return (await _ch.invokeMethod<String>('installedSignature')) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<String> archiveSignature(String path) async {
    if (kIsWeb) return '';
    try {
      return (await _ch.invokeMethod<String>('archiveSignature', <String, dynamic>{'path': path})) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<bool> canInstall() async {
    if (kIsWeb) return false;
    try {
      return (await _ch.invokeMethod<bool>('canInstall')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestInstallPermission() async {
    if (kIsWeb) return false;
    try {
      return (await _ch.invokeMethod<bool>('requestInstallPermission')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> install(String path) async {
    if (kIsWeb) return 'unsupported';
    try {
      return (await _ch.invokeMethod<String>('install', <String, dynamic>{'path': path})) ?? 'failed';
    } catch (e) {
      return e.toString();
    }
  }
}

/// What the panel says, held in one place so a screen can read it without
/// asking again on every rebuild.
class AppUpdates extends ChangeNotifier {
  AppUpdates._();
  static final AppUpdates instance = AppUpdates._();

  AppConfig? config;
  AppRelease? release;
  bool loaded = false;
  bool checking = false;
  String? lastError;

  /// Set when he presses "Later" on a sheet he is allowed to close.
  bool dismissed = false;

  /// Set when he closes the announcement strip.
  bool bannerClosed = false;

  /// True when the console has disabled this account. Read from the caller's
  /// own profiles row on every load, and the session is dropped when it is set:
  /// a disabled account must not keep a working session on the phone.
  bool disabled = false;

  DateTime? _lastCheck;

  /// True when the phone has to update before it can be used: the panel's
  /// minimum supported code is above this build.
  bool get forced {
    final int min = config?.minSupportedCode ?? 0;
    return min > 0 && installedVersionCode < min;
  }

  bool get hasUpdate => release != null && release!.versionCode > installedVersionCode;

  bool get showSheet => hasUpdate && (forced || !dismissed);

  bool get maintenance => config?.maintenance == true;

  /// A disabled account is refused here, and again by the database: the RLS
  /// policies call account_is_active(), so a session that survives this check
  /// still cannot read or write a row.
  bool get accountBlocked => disabled;

  /// Drops the session. Called when a load finds the account disabled, and by
  /// the wall's own button.
  Future<void> signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      // A sign-out that cannot reach the network still clears the local
      // session on the next launch; the wall stays up regardless.
    }
  }

  bool get showBanner {
    final String text = config?.bannerText(false) ?? '';
    final String ar = config?.bannerText(true) ?? '';
    return config?.bannerOn == true &&
        (text.isNotEmpty || ar.isNotEmpty) &&
        !bannerClosed;
  }

  /// Reads both rows. A failure is kept as [lastError] and the last good answer
  /// stays: a phone with no signal must not lose the banner it was showing.
  Future<void> load({bool force = false}) async {
    if (checking) return;
    if (!force && _lastCheck != null && DateTime.now().difference(_lastCheck!) < const Duration(hours: 6)) {
      return;
    }
    checking = true;
    notifyListeners();
    try {
      final client = Supabase.instance.client;
      final dynamic cfgRow = await client.from('app_config').select().eq('id', 1).maybeSingle();
      final dynamic relRows = await client
          .from('app_releases')
          .select()
          .eq('is_current', true)
          .order('version_code', ascending: false)
          .limit(1);
      // An empty panel is not an error and must change nothing on screen: no
      // config row leaves maintenance and the banner off, no release row leaves
      // the sheet away, and the app opens exactly as it would without any of
      // this. Only a row the panel actually published can put anything in front
      // of him.
      if (cfgRow is Map<String, dynamic>) {
        config = AppConfig.fromRow(cfgRow);
      } else {
        config = null;
      }
      if (relRows is List && relRows.isNotEmpty) {
        release = AppRelease.fromRow(relRows.first as Map<String, dynamic>);
      } else {
        release = null;
      }
      // The caller's own row, for the disabled flag. The read is allowed for a
      // disabled account on purpose, so the app can say why it is refusing.
      final String? me = client.auth.currentUser?.id;
      if (me != null) {
        try {
          final dynamic prof = await client
              .from('profiles')
              .select('disabled')
              .eq('id', me)
              .maybeSingle();
          final bool now = prof is Map<String, dynamic> && prof['disabled'] == true;
          if (now && !disabled) {
            disabled = true;
            // Signed out here rather than only drawn on: the wall is the
            // explanation, the sign-out is the enforcement.
            unawaited(signOut());
          } else if (!now) {
            disabled = false;
          }
        } catch (_) {
          // A failed read leaves the last answer: a phone with no signal must
          // not lock itself out because a check did not arrive.
        }
      }
      loaded = true;
      lastError = null;
      _lastCheck = DateTime.now();
    } catch (e) {
      // Unreachable, signed out, or a schema that has not been run yet: the
      // phone keeps the last answer it had and shows nothing new. A check that
      // failed is never a sheet, and never a reason the app does not open.
      lastError = e.toString();
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  /// The row the panel shows about this phone: when it was last seen, what
  /// build it runs and what it is. Written after the session lands, so it is
  /// the account's own row that carries it.
  Future<void> reportPresence() async {
    if (kIsWeb) return;
    try {
      final String device = await UpdatePlatform.device();
      await profile.saveAccountProfile(<String, dynamic>{
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
        'app_version': installedVersionName,
        'app_version_code': installedVersionCode,
        'device': device,
      });
    } catch (_) {
      // A profile row that cannot be written is not worth a word on screen:
      // nothing the app does depends on it.
    }
  }

  /// Called from Settings. Forces a read and returns whether there is anything
  /// to install, so the row can say so.
  Future<bool> checkNow() async {
    await load(force: true);
    dismissed = false;
    notifyListeners();
    return hasUpdate;
  }

  void later() {
    if (forced) return;
    dismissed = true;
    notifyListeners();
  }

  void closeBanner() {
    bannerClosed = true;
    notifyListeners();
  }

  /// Downloads the release, proves it is the file the panel published and the
  /// app this phone already runs, then opens Android's installer.
  Future<InstallReport> downloadAndInstall(
    AppRelease rel, {
    void Function(double progress)? onProgress,
    UpdateCancel? cancel,
  }) async {
    if (kIsWeb) return const InstallReport(InstallOutcome.refused, 'web');
    Directory? dir;
    File? file;
    try {
      dir = await getTemporaryDirectory();
      file = File('${dir.path}/moneyday-${rel.versionName}-arm64.apk');
      // Android hands the install permission on its own screen, and the app is
      // paused or killed while it is there. A file that survived that trip is
      // the file the panel published, and it is proved below: downloading it a
      // second time makes him wait for the same 32 MB twice, which is exactly
      // what he reported. Only a wrong-sized leftover is thrown away.
      // A file that survived the trip to the install-permission screen is
      // proved by its hash, not by its size: two releases can weigh the same,
      // and this one and the last one do. A file that does not hash to the
      // published value is thrown away and fetched again, which is the only
      // honest way to be sure it is not an older build wearing the new name.
      final bool alreadyHere = await file.exists() &&
          await file.length() == rel.sizeBytes &&
          (await _hashOf(file)) == rel.sha256.toLowerCase();
      if (!alreadyHere && await file.exists()) await file.delete();
      final http.Client client = http.Client();
      if (alreadyHere) {
        client.close();
        // The file is already here and proved: the sheet opens showing a full
        // bar rather than starting at zero, which is what made him think the
        // download had restarted after the permission screen.
        onProgress?.call(1.0);
        return await _proveAndInstall(file, rel);
      }
      final http.StreamedResponse resp =
          await client.send(http.Request('GET', Uri.parse(rel.apkUrl)));
      if (resp.statusCode != 200) {
        client.close();
        return InstallReport(InstallOutcome.network, 'HTTP ${resp.statusCode}');
      }
      final int total = resp.contentLength ?? rel.sizeBytes;
      int got = 0;
      final IOSink sink = file.openWrite();
      await for (final List<int> chunk in resp.stream) {
        if (cancel?.cancelled == true) {
          await sink.close();
          client.close();
          if (await file.exists()) await file.delete();
          return const InstallReport(InstallOutcome.cancelled);
        }
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress?.call((got / total).clamp(0.0, 1.0));
      }
      await sink.close();
      client.close();
      if (cancel?.cancelled == true) {
        if (await file.exists()) await file.delete();
        return const InstallReport(InstallOutcome.cancelled);
      }

      return await _proveAndInstall(file, rel);
    } catch (e) {
      return InstallReport(InstallOutcome.network, e.toString());
    }
  }


  /// The sha256 of a file on disk, in the same form the panel publishes.
  static Future<String> _hashOf(File file) async {
    final Digest digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase();
  }

  /// Proves a downloaded file is the one the panel published and the app this
  /// phone already runs, then opens Android's installer. It is apart from the
  /// download so a file that survived the trip to the install-permission screen
  /// is proved and installed without being fetched a second time.
  Future<InstallReport> _proveAndInstall(File file, AppRelease rel) async {
    try {
      final Digest digest = await sha256.bind(file.openRead()).first;
      if (digest.toString().toLowerCase() != rel.sha256) {
        await file.delete();
        return InstallReport(InstallOutcome.hashMismatch, digest.toString());
      }

      final String installed = await UpdatePlatform.installedSignature();
      final String archive = await UpdatePlatform.archiveSignature(file.path);
      if (installed.isEmpty || archive.isEmpty || installed.toLowerCase() != archive.toLowerCase()) {
        await file.delete();
        return InstallReport(InstallOutcome.signatureMismatch, 'installed=$installed archive=$archive');
      }

      if (!await UpdatePlatform.canInstall()) {
        await UpdatePlatform.requestInstallPermission();
        return const InstallReport(InstallOutcome.notAllowed);
      }

      final String answer = await UpdatePlatform.install(file.path);
      if (answer == 'started') return const InstallReport(InstallOutcome.started);
      return InstallReport(InstallOutcome.refused, answer);
    } catch (e) {
      return InstallReport(InstallOutcome.network, e.toString());
    }
  }
}

/// The panel's rows are the only thing that can move a phone off a build, so
/// they are read on launch and again when the app comes back after six hours.
bool shouldRecheck(DateTime? last) =>
    last == null || DateTime.now().difference(last) >= const Duration(hours: 6);

/// Kept for the tests: the JSON the panel writes for a release row.
String debugReleaseJson(AppRelease r) => jsonEncode(<String, dynamic>{
      'version_name': r.versionName,
      'version_code': r.versionCode,
      'sha256': r.sha256,
      'size_bytes': r.sizeBytes,
    });
