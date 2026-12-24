/// The three things the admin panel can put on top of the app: maintenance, an
/// announcement strip, and a new build.
///
/// It sits above the shell and below the lock, so nothing here can be seen
/// while the app is locked, and nothing here can hide the lock.
library;

import 'package:flutter/material.dart';

import '../data/app_updates.dart';
import '../design/tokens.dart';

/// Copy for the update surface. Written here rather than in [MoneyStrings]
/// because these words are the panel's, not the app's screens': the release
/// notes come from the database, and only the labels are ours.
class _UpdateWords {
  const _UpdateWords(this.ar);
  final bool ar;

  String get title => ar ? 'تحديث جديد' : 'New build';
  String get ready => ar ? 'جاهز للتنزيل' : 'Ready to install';
  String get now => ar ? 'حدّث دلوقتي' : 'Update now';
  String get later => ar ? 'بعدين' : 'Later';
  String get downloading => ar ? 'جاري التنزيل' : 'Downloading';
  String get verifying => ar ? 'بنتأكد من الملف' : 'Checking the file';
  String get installing => ar ? 'بنديك للمثبّت' : 'Handing it to the installer';
  String get allowInstall => ar
      ? 'المتصفح محتاج إذن تثبيت التطبيقات. افتح الإعداد اللي هيتفتح، فعّل التثبيت، وارجع اضغط حدّث دلوقتي تاني.'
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
  /// What pressing the button actually does, and what it does not touch. Two
  /// sentences, because an update is the one place a money app has to say
  /// plainly that nothing of his is being replaced.
  String get installsHere => ar
      ? 'بيتثبت من جوّه التطبيق، من غير ما تفتح المتصفح ولا تنزّل حاجة لوحدك.'
      : 'It installs from inside the app. You do not open a browser or fetch anything yourself.';
  String get dataUntouched => ar
      ? 'بياناتك مش هتتلمس: نفس الحساب، ونفس الحركات، وكل حاجة على التليفون زي ما هي.'
      : 'Your data is not touched: same account, same entries, and everything on the phone stays as it is.';
  String sizeLabel(int bytes) {
    final double mb = bytes / (1024 * 1024);
    return ar ? '${mb.toStringAsFixed(1)} ميجا' : '${mb.toStringAsFixed(1)} MB';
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
  String _stage = '';
  String _problem = '';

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
    setState(() {
      _busy = true;
      _progress = 0;
      _problem = '';
      _stage = w.downloading;
    });
    final InstallReport report = await _u.downloadAndInstall(
      rel,
      onProgress: (double p) {
        if (!mounted) return;
        setState(() {
          _progress = p;
          _stage = p >= 1 ? w.verifying : w.downloading;
        });
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (report.outcome) {
        case InstallOutcome.started:
          _stage = w.installing;
          _problem = '';
        case InstallOutcome.notAllowed:
          _stage = '';
          _problem = w.allowInstall;
        case InstallOutcome.hashMismatch:
          _stage = '';
          _problem = w.hashMismatch;
        case InstallOutcome.signatureMismatch:
          _stage = '';
          _problem = w.signatureMismatch;
        case InstallOutcome.network:
          _stage = '';
          _problem = w.network;
        case InstallOutcome.refused:
          _stage = '';
          _problem = w.refused;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.palette;
    final _UpdateWords w = _UpdateWords(widget.ar);
    final bool dark = !p.bright;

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
              color: dark ? const Color(0xFF141922) : const Color(0xFFFFFFFF),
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
          Positioned.fill(
            child: ColoredBox(color: const Color(0xCC000000)),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Material(
                color: dark ? const Color(0xFF0F1217) : const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(w.title, style: TextStyle(color: p.ink, fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(
                        '${rel.versionName} · ${w.sizeLabel(rel.sizeBytes)}',
                        style: TextStyle(color: p.ink2, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        rel.notes(widget.ar),
                        style: TextStyle(color: p.ink, fontSize: 14, height: 1.5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        w.installsHere,
                        style: TextStyle(color: p.ink2, fontSize: 13, height: 1.45),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        w.dataUntouched,
                        style: TextStyle(color: p.ink2, fontSize: 13, height: 1.45),
                      ),
                      if (_busy) ...<Widget>[
                        const SizedBox(height: 18),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _progress == 0 ? null : _progress,
                            minHeight: 6,
                            backgroundColor: p.rim,
                            valueColor: AlwaysStoppedAnimation<Color>(kAccent),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(_stage, style: TextStyle(color: p.ink2, fontSize: 12)),
                      ],
                      if (_problem.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        Text(
                          _problem,
                          style: TextStyle(color: p.neg, fontSize: 13, height: 1.45),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          if (!_u.forced)
                            TextButton(
                              onPressed: _busy ? null : _u.later,
                              child: Text(w.later, style: TextStyle(color: p.ink2)),
                            ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _busy ? null : () => _install(rel),
                            style: FilledButton.styleFrom(
                              backgroundColor: kAccent,
                              foregroundColor: dark ? Colors.black : Colors.white,
                              minimumSize: const Size(132, 48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: Text(w.now),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
