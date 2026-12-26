/// The three things the admin panel can put on top of the app: maintenance, an
/// announcement strip, and a new build.
///
/// It sits above the shell and below the lock, so nothing here can be seen
/// while the app is locked, and nothing here can hide the lock.
library;

import 'package:flutter/material.dart';

import '../data/app_updates.dart';
import '../data/format.dart' show localizeDigits;
import '../design/tokens.dart';

/// Copy for the update surface. Written here rather than in [MoneyStrings]
/// because these words are the panel's, not the app's screens': the release
/// notes come from the database, and only the labels are ours.
class _UpdateWords {
  const _UpdateWords(this.ar);
  final bool ar;

  /// Arabic-Indic digits in Arabic, Latin in English: the sheet was approved
  /// with them, and it is the one screen where he asked for them by name.
  String _digits(String v) => ar ? localizeDigits(v) : v;

  String get title => ar ? 'موني داي' : 'Moneyday';
  String get available => ar ? 'تحديث متاح' : 'Update available';
  String get whatsNew => ar ? 'الجديد' : "What's new";
  String get dataUntouched => ar ? 'بياناتك مش هتتلمس.' : 'Your data is not touched.';
  String get now => ar ? 'حدّث دلوقتي' : 'Update now';
  String get later => ar ? 'بعدين' : 'Later';
  String get downloading => ar ? 'جاري التنزيل' : 'Downloading';
  // The sheet covers the screen while it downloads, so it must not tell him he
  // can carry on using the app underneath it. It says where the download goes
  // and that it stays here until it is done.
  String get keepUsing => ar
      ? 'التنزيل جوه التطبيق. سيب الشاشة دي مفتوحة لحد ما يخلص.'
      : 'It downloads inside the app. Keep this screen open until it finishes.';
  String get cancel => ar ? 'إلغاء' : 'Cancel';
  String get hide => ar ? 'صغّر الإشعار' : 'Hide the notice';
  String get allowInstall => ar
      ? 'أندرويد محتاج إذن تثبيت التطبيقات. فعّله في الشاشة اللي هتفتح، وارجع اضغط حدّث دلوقتي تاني.'
      : 'Android needs permission to install apps from Moneyday. Turn it on in the screen that opens, then press Update now again.';
  String get hashMismatch => ar
      ? 'الملف اللي نزل مش هو اللي المنشور. اتمسح، ومش هيتثبت.'
      : 'The downloaded file is not the one that was published. It was deleted and will not be installed.';
  String get signatureMismatch => ar
      ? 'الملف مش موقّع بنفس مفتاح التطبيق. اتمسح، ومش هيتثبت.'
      : 'The file is not signed with this app\'s key. It was deleted and will not be installed.';
  String get network => ar
      ? 'التنزيل ماقدرش يكمل. جرّب تاني لما الشبكة تبقى أحسن.'
      : 'The download did not finish. Try again when the connection is better.';
  String get refused => ar ? 'المثبّت مافتحش. جرّب تاني.' : 'The installer did not open. Try again.';
  String get maintenance => ar ? 'صيانة' : 'Maintenance';

  /// A disabled account. Says what happened and who to ask, not "error".
  String get accountOff => ar ? 'الحساب مقفول' : 'Account disabled';
  String get accountOffBody => ar
      ? 'الحساب ده اتقفل من لوحة الإدارة، فمش هينفع يفتح التطبيق ولا يقرا أو يكتب بيانات. لو ده مش مقصود، كلّم صاحب التطبيق.'
      : 'This account was disabled from the admin panel, so the app will not open and no data can be read or written. If this was not intended, ask the app owner.';
  String get signOut => ar ? 'تسجيل الخروج' : 'Sign out';

  /// "31.6 ميجا" / "31.6 MB".
  String size(int bytes) {
    final String mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return ar ? '${_digits(mb)} ميجا' : '$mb MB';
  }

  /// "45% · 14.3 من 31.6 ميجا"
  String progress(double fraction, int got, int total) {
    final String pct = '${_digits((fraction * 100).round().toString())}%';
    if (total <= 0) return pct;
    final String done = _digits((got / (1024 * 1024)).toStringAsFixed(1));
    return ar ? '$pct · $done من ${size(total)}' : '$pct · $done of ${size(total)}';
  }
}

class UpdateGate extends StatefulWidget {
  const UpdateGate({
    super.key,
    required this.child,
    required this.palette,
    required this.ar,
  });

  final Widget child;
  final Palette palette;
  final bool ar;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  final AppUpdates _u = AppUpdates.instance;
  bool _busy = false;
  double _progress = 0;
  int _got = 0;
  int _total = 0;
  String _problem = '';
  UpdateCancel? _cancel;
  /// True while the download shows as the quiet line at the top instead of the
  /// bar. A download starts here: he asked for the simple version, so the line
  /// with the percentage is what he gets the moment the file starts moving, and
  /// the bar with Cancel is one tap away if he wants the detail. The download
  /// carries on either way: the gate stays mounted above the shell.
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _u.addListener(_changed);
    // The rows are read as soon as the shell exists: the session is what makes
    // the read possible, and the shell only exists after it.
    _u.load();
    _u.reportPresence();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _u.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the app after a long pause is the second moment the panel
    // is read: a build published while it was in his pocket shows up here.
    if (state == AppLifecycleState.resumed) _u.load();
  }

  Future<void> _install(AppRelease rel) async {
    final _UpdateWords w = _UpdateWords(widget.ar);
    final UpdateCancel token = UpdateCancel();
    setState(() {
      _busy = true;
      _progress = 0;
      _got = 0;
      _total = rel.sizeBytes;
      _problem = '';
      _cancel = token;
      // The download opens as the line at the top, not as a bar he has to push
      // down first: nothing to dismiss before the app is his again.
      _hidden = true;
    });
    final InstallReport report = await _u.downloadAndInstall(
      rel,
      cancel: token,
      onProgress: (double p) {
        if (!mounted) return;
        setState(() {
          _progress = p;
          _got = (p * (rel.sizeBytes > 0 ? rel.sizeBytes : 1)).round();
        });
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _cancel = null;
      switch (report.outcome) {
        case InstallOutcome.started:
          _problem = '';
        case InstallOutcome.notAllowed:
          _problem = w.allowInstall;
        case InstallOutcome.hashMismatch:
          _problem = w.hashMismatch;
        case InstallOutcome.signatureMismatch:
          _problem = w.signatureMismatch;
        case InstallOutcome.network:
          _problem = w.network;
        case InstallOutcome.refused:
          _problem = w.refused;
        case InstallOutcome.cancelled:
          _problem = '';
      }
    });
  }

  /// Cancel stops the download and closes the sheet, exactly like Later. The
  /// file is deleted by the download loop itself.
  void _cancelDownload() {
    _cancel?.cancel();
    setState(() {
      _busy = false;
      _cancel = null;
    });
    _u.later();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.palette;
    final _UpdateWords w = _UpdateWords(widget.ar);

    if (_u.accountBlocked) {
      // A wall, like maintenance: nothing of the app is drawn behind it. The
      // session is already being dropped by AppUpdates; this is the reason, and
      // the database refuses the same account on its own account.
      return ColoredBox(
        color: p.canvas,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.block_rounded, size: 44, color: kAccent),
                const SizedBox(height: 16),
                Text(
                  w.accountOff,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Text(
                  w.accountOffBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink2, fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _u.signOut,
                  style: FilledButton.styleFrom(backgroundColor: kAccent),
                  child: Text(w.signOut),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_u.maintenance) {
      // Maintenance is a wall, not a sheet: nothing of the app is drawn behind
      // it, so there is no half-usable app underneath.
      return ColoredBox(
        color: p.canvas,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.build_circle_outlined, size: 44, color: kAccent),
                const SizedBox(height: 16),
                Text(
                  w.maintenance,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink, fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Text(
                  _u.config?.maintenanceText(widget.ar) ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.ink2, fontSize: 14, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final AppRelease? rel = _u.release;
    final bool sheet = _u.showSheet && rel != null;

    return Stack(
      children: <Widget>[
        widget.child,
        if (_u.showBanner)
          Positioned(
            left: 12,
            right: 12,
            top: MediaQuery.of(context).padding.top + 8,
            child: Material(
              color: p.sheet,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.campaign_outlined, size: 18, color: kAccent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _u.config?.bannerText(widget.ar) ?? '',
                        style: TextStyle(color: p.ink, fontSize: 13, height: 1.4),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, size: 18, color: p.ink2),
                      onPressed: _u.closeBanner,
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (sheet) ...<Widget>[
          // A modal sheet that only Later or Cancel can close: a tap outside is
          // swallowed rather than dismissive, and there is no drag handle. While
          // the download runs there is no scrim and no full sheet, only a bar at
          // the bottom: he was told he could keep working, and now he can.
          if (!_busy)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: ColoredBox(color: const Color(0xB3000000)),
              ),
            ),
          if (_busy && _hidden)
            Positioned(
              left: 12,
              right: 12,
              top: MediaQuery.of(context).padding.top + 8,
              child: GestureDetector(
                onTap: () => setState(() => _hidden = false),
                child: Material(
                  color: p.sheet,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: _progress == 0 ? null : _progress,
                            valueColor: AlwaysStoppedAnimation<Color>(kAccent),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${w.downloading} · ${w.progress(_progress, _got, _total)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.ink, fontSize: 12.5, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            Align(
              alignment: Alignment.bottomCenter,
              // Above the dock, not on it: the notice is an interruption, and
              // the navigation under it is not his to lose while it shows.
              child: Padding(
                padding: EdgeInsets.only(bottom: _busy ? 86 : 0),
                child: _busy ? _downloadBar(p, w) : _sheet(p, w, rel),
              ),
            ),
        ],
      ],
    );
  }

  /// The download, as a bar instead of a wall: the app stays his while it runs.
  Widget _downloadBar(Palette p, _UpdateWords w) {
    return Material(
      color: p.sheet,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  value: _progress == 0 ? null : _progress,
                  valueColor: AlwaysStoppedAnimation<Color>(kAccent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${w.downloading} · ${w.progress(_progress, _got, _total)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.ink, fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
              IconButton(
                tooltip: w.hide,
                icon: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: p.ink2),
                onPressed: () => setState(() => _hidden = true),
              ),
              TextButton(
                onPressed: _cancelDownload,
                child: Text(w.cancel, style: TextStyle(color: p.ink2, fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheet(Palette p, _UpdateWords w, AppRelease rel) {
    final bool dark = !p.bright;
    // The panel's notes are written by hand, and one of them repeated the
    // sheet's own closing line word for word, so it printed twice. Any note
    // line that says the same thing as the fixed line is dropped here, in
    // either language, whatever the release row carries.
    String plain(String v) =>
        v.trim().replaceFirst(RegExp(r'[.\u061F!]+$'), '').toLowerCase();
    final Set<String> said = <String>{
      plain(_UpdateWords(false).dataUntouched),
      plain(_UpdateWords(true).dataUntouched),
    };
    final List<String> notes = rel
        .notes(widget.ar)
        .split(RegExp(r'\r?\n'))
        .map((String l) => l.replaceFirst(RegExp(r'^\s*[-•*]\s*'), '').trim())
        .where((String l) => l.isNotEmpty)
        .where((String l) => !said.contains(plain(l)))
        .take(3)
        .toList();

    return Material(
      color: p.sheet,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/brand/app_icon.png',
                      width: 44,
                      height: 44,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${w.title} ${rel.versionName}',
                          style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${w.available} · ${w.size(rel.sizeBytes)}',
                          style: TextStyle(color: p.ink2, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (!_busy) ...<Widget>[
                Text(w.whatsNew, style: TextStyle(color: p.ink, fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final String line in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('·  ', style: TextStyle(color: p.ink2, fontSize: 13, height: 1.45)),
                        Expanded(
                          child: Text(
                            line,
                            style: TextStyle(color: p.ink2, fontSize: 13, height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                Text(w.dataUntouched, style: TextStyle(color: p.ink2, fontSize: 13, height: 1.45)),
              ] else ...<Widget>[
                Row(
                  children: <Widget>[
                    Text(w.downloading, style: TextStyle(color: p.ink, fontSize: 13, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text(
                      w.progress(_progress, _got, _total),
                      style: TextStyle(color: p.ink2, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _progress == 0 ? null : _progress,
                    minHeight: 6,
                    backgroundColor: p.track,
                    valueColor: AlwaysStoppedAnimation<Color>(kAccent),
                  ),
                ),
                const SizedBox(height: 10),
                Text(w.keepUsing, style: TextStyle(color: p.ink2, fontSize: 13, height: 1.45)),
              ],
              if (_problem.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(_problem, style: TextStyle(color: p.neg, fontSize: 13, height: 1.45)),
              ],
              const SizedBox(height: 18),
              if (!_busy) ...<Widget>[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () => _install(rel),
                    style: FilledButton.styleFrom(
                      backgroundColor: kAccent,
                      foregroundColor: dark ? Colors.white : Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(w.now, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
                if (!_u.forced)
                  Center(
                    child: TextButton(
                      onPressed: _u.later,
                      child: Text(w.later, style: TextStyle(color: p.ink2, fontSize: 14)),
                    ),
                  ),
              ] else
                Center(
                  child: TextButton(
                    onPressed: _cancelDownload,
                    child: Text(w.cancel, style: TextStyle(color: p.ink2, fontSize: 14)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
