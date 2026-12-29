import 'package:flutter/material.dart';

import 'data.dart';
import 'activity_screen.dart';
import 'analytics_screen.dart';
import 'releases_screen.dart';
import 'settings_screen.dart';
import 'users_screen.dart';
import 'design/tokens.dart';

/// The words. Arabic is written here, not translated at runtime, and every
/// number that appears goes through [localizeDigits].
class T {
  const T(this.ar);
  final bool ar;

  String get overview => ar ? 'نظرة عامة' : 'Overview';
  String get users => ar ? 'المستخدمون' : 'Users';
  String get releases => ar ? 'الإصدارات' : 'Releases';
  String get settings => ar ? 'الإعدادات' : 'Settings';
  String get activity => ar ? 'السجل' : 'Activity';
  String get analytics => ar ? 'الزيارات' : 'Analytics';
  String get today => ar ? 'النهارده' : 'Today';
  String get days7 => ar ? '٧ أيام' : '7 days';
  String get days30 => ar ? '٣٠ يوم' : '30 days';
  String get loads => ar ? 'فتحات' : 'Opens';
  String get visitors => ar ? 'زوار' : 'Visitors';
  String get trials => ar ? 'تجارب' : 'Trials';
  String get apks => ar ? 'تحميلات' : 'Downloads';
  String get lastHit => ar ? 'آخر زيارة' : 'Last visit';
  String get byHost => ar ? 'الموقع' : 'By site';
  String get hourByHour => ar ? 'بالساعة، النهارده' : 'Hour by hour, today';
  String get dayByDay => ar ? 'يوم بيوم' : 'Day by day';
  String get peak => ar ? 'أزحم ساعة' : 'Busiest';
  String get best => ar ? 'أحسن يوم' : 'Best day';
  String get openOne => ar ? 'فتحة' : 'open';
  String get visitorOne => ar ? 'زائر' : 'visitor';
  String get trialOne => ar ? 'تجربة' : 'trial';
  String get downloadOne => ar ? 'تحميل' : 'download';
  String get noVisits => ar
      ? 'مفيش زيارات متسجلة لسه. أول ما حد يفتح، الرقم يبان هنا.'
      : 'No visits recorded yet. The first visit will show here.';

  String get usersStat => ar ? 'المستخدمون' : 'Users';
  String get activeToday => ar ? 'نشِط اليوم' : 'Active today';
  String get joinedToday => ar ? 'انضم اليوم' : 'Joined today';
  String get currentRelease => ar ? 'الإصدار الحالي' : 'Current release';
  String get notConnected => ar
      ? 'الشاشة جاهزة، والبيانات لسه. مفيش أي رقم هنا متخترع.'
      : 'The screen is built; the data is not wired yet. Nothing here is invented.';
  String get searchUsers => ar ? 'ابحث بالاسم أو الإيميل' : 'Search by name or email';
  String get publish => ar ? 'نشر تحديث' : 'Publish update';
  String get share => ar ? 'شير' : 'Share';
  String get shareApk => ar
      ? 'شير آخر نسخة مع أي حد'
      : 'Share the latest APK with anyone';
  String get maintenance => ar ? 'وضع الصيانة' : 'Maintenance mode';
  String get banner => ar ? 'شريط الإعلان' : 'Announcement strip';
  String get signups => ar ? 'فتح التسجيل' : 'Signups open';
  String get minCode => ar ? 'أقل إصدار مدعوم' : 'Minimum supported code';
  String get noRelease => ar ? 'مفيش إصدار منشور' : 'No release published';
  String get nothingYet => ar ? 'مفيش حركة بعد' : 'Nothing recorded yet';
  String get signIn => ar ? 'تسجيل الدخول بجوجل' : 'Sign in with Google';
  String get signOut => ar ? 'تسجيل الخروج' : 'Sign out';
  String get gateBody => ar
      ? 'الدخول للمدير بس. أي حساب تاني بيشوف رسالة إنه مش مدير.'
      : 'Only the admin gets in. Any other account sees a plain message.';
  String get noMinimum => ar ? 'بدون حد أدنى' : 'None';
  String get maintEn => ar ? 'رسالة الصيانة بالإنجليزي' : 'Maintenance message in English';
  String get maintAr => ar ? 'رسالة الصيانة بالعربي' : 'Maintenance message in Arabic';
  String get stripEn => ar ? 'نص الشريط بالإنجليزي' : 'Strip text in English';
  String get stripAr => ar ? 'نص الشريط بالعربي' : 'Strip text in Arabic';
  String get save => ar ? 'حفظ' : 'Save';
  String get savedToServer => ar ? 'محفوظ على السيرفر.' : 'Saved on the server.';
  String get actClaim => ar ? 'أول مدير' : 'Admin claimed';
  String get actDisable => ar ? 'إيقاف حساب' : 'Account disabled';
  String get actEnable => ar ? 'تفعيل حساب' : 'Account enabled';
  String get actMakeAdmin => ar ? 'صلاحية مدير' : 'Made an admin';
  String get actRemoveAdmin => ar ? 'شيل صلاحية مدير' : 'Removed admin';
  String get actPublish => ar ? 'نشر إصدار' : 'Published a release';
  String get actSaveConfig => ar ? 'حفظ الإعدادات' : 'Saved settings';
  String get currentBadge => ar ? 'الحالي' : 'Current';
  String get size => ar ? 'الحجم' : 'Size';
  String get pickApk => ar ? 'اختار ملف APK' : 'Choose the APK file';
  String get versionName => ar ? 'رقم الإصدار' : 'Version name';
  String get versionCode => ar ? 'كود الإصدار' : 'Version code';
  String get notesEn => ar ? 'ملاحظات بالإنجليزي' : 'Notes in English';
  String get notesAr => ar ? 'ملاحظات بالعربي' : 'Notes in Arabic';
  String get publishNeeds => ar
      ? 'محتاج رقم إصدار وكود وملف APK.'
      : 'A version name, a version code and an APK file are needed.';
  String get stepUpload => ar ? 'برفع الملف...' : 'Uploading the file...';
  String get stepCopy => ar ? 'بنقل نسخة لأحدث إصدار...' : 'Copying to the latest path...';
  String get stepRecord => ar ? 'بسجّل الإصدار...' : 'Recording the version...';
  String get stepVerify => ar ? 'بتأكد إن الملف اللي على السيرفر هو نفسه...' : 'Checking the file on the server is the same file...';
  String get stepFlip => ar ? 'بخلّي الإصدار ده هو الحالي...' : 'Making this the current version...';
  String get stepAudit => ar ? 'بسجّل الحركة...' : 'Writing the audit row...';
  String get nobody => ar ? 'لا أحد' : '0';
  String get you => ar ? 'أنت' : 'You';
  String get noUsers => ar ? 'مفيش حسابات' : 'No accounts';
  String get loadMore => ar ? 'هات الباقي' : 'Load more';
  String get disable => ar ? 'إيقاف' : 'Disable';
  String get enable => ar ? 'تفعيل' : 'Enable';
  String get makeAdmin => ar ? 'خليه مدير' : 'Make admin';
  String get removeAdmin => ar ? 'شيل صلاحية المدير' : 'Remove admin';
  String get confirmDisable => ar ? 'توقف الحساب ده؟' : 'Disable this account?';
  String get confirmEnable => ar ? 'ترجّع الحساب ده؟' : 'Enable this account again?';
  String get confirmMakeAdmin => ar ? 'يدّيه صلاحية مدير؟' : 'Make this account an admin?';
  String get confirmRemoveAdmin => ar ? 'تشيل صلاحية المدير؟' : 'Remove admin from this account?';
  String get confirm => ar ? 'أيوه' : 'Confirm';
  String get cancel => ar ? 'إلغاء' : 'Cancel';
  String get adminBadge => ar ? 'مدير' : 'Admin';
  String get delete => ar ? 'حذف' : 'Delete';
  String get confirmDelete => ar ? 'حذف الحساب نهائيًا؟' : 'Delete this account for good?';
  String get deleteBody => ar
      ? 'الحساب وكل اللي عليه هيتمسح خلاص، ومش هينفع ترجعهم. مفيش رجوع بعد كده.'
      : 'The account and everything it owns are removed, and cannot be brought back. This cannot be undone.';
  String get disabledBadge => ar ? 'موقوف' : 'Disabled';
  String get joined => ar ? 'انضم' : 'Joined';
  String get lastSeen => ar ? 'آخر ظهور' : 'Last seen';
  String get reading => ar ? 'بأقرأ من السيرفر...' : 'Reading from the server...';
  String get checkingAccount => ar ? 'بأتأكد من الحساب...' : 'Checking the account...';
  String get notAdminTitle => ar ? 'الحساب ده مش مدير' : 'This account is not an admin';
  String get notAdminBody => ar
      ? 'مفيش حاجة تانية هنا. لو المفروض يبقى لك صلاحية، كلّم صاحب التطبيق.'
      : 'There is nothing else here. If this account should have access, ask the app owner.';

  String dash() => ar ? '—' : '—';

  /// A dash and a figure carry no direction of their own, so a Text holding one
  /// takes the paragraph direction from here rather than resolving to LTR and
  /// sitting on the wrong edge in Arabic.
  TextDirection get dir => ar ? TextDirection.rtl : TextDirection.ltr;
}

class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.ar,
    this.initialIndex = 0,
    this.load,
    this.data,
    this.meId,
  });
  final bool ar;

  /// The overview's loader. Null means no session behind the shell (captures),
  /// and every figure stays a dash rather than becoming a zero.
  final Future<OverviewData> Function()? load;

  /// The client the list screens read through. Null in captures.
  final AdminData? data;

  /// The signed-in admin's own id, so their row cannot offer to lock them out.
  final String? meId;

  /// Which tab opens first. Only captures use anything but zero.
  final int initialIndex;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  late int _index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Palette p = dark ? Palette.dark : Palette.light;
    final T t = T(widget.ar);

    final List<Widget> screens = <Widget>[
      _Overview(p: p, t: t, load: widget.load),
      UsersScreen(
        p: p,
        t: t,
        read: widget.data?.users,
        write: widget.data?.setUserFlag,
        remove: widget.data?.deleteUser,
        meId: widget.meId,
        header: _Header(p: p, title: t.users, sub: '', t: t),
      ),
      ReleasesScreen(
        p: p,
        t: t,
        read: widget.data?.releases,
        publish: widget.data?.publish,
        header: _Header(p: p, title: t.releases, sub: '', t: t),
      ),
      AnalyticsScreen(
        p: p,
        t: t,
        read: widget.data?.webStats,
        header: _Header(p: p, title: t.analytics, sub: '', t: t),
      ),
      SettingsScreen(
        p: p,
        t: t,
        read: widget.data?.config,
        save: widget.data?.saveConfig,
        header: _Header(p: p, title: t.settings, sub: '', t: t),
      ),
      ActivityScreen(
        p: p,
        t: t,
        read: widget.data?.actions,
        header: _Header(p: p, title: t.activity, sub: '', t: t),
      ),
    ];

    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: p.canvas,
        // One layout for both outputs: the phone fills the width, the laptop
        // gets the same column centred at a readable measure instead of cards
        // stretched across the whole screen.
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: screens[_index],
            ),
          ),
        ),
        // The dock is a phone pill, not a laptop ribbon: on a wide screen it
        // stays the width of the column and sits centred.
        bottomNavigationBar: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Container(
          decoration: BoxDecoration(
            color: p.dock,
            border: Border(top: BorderSide(color: p.ring)),
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: p.dock,
              indicatorColor: kAccent.withValues(alpha: 0.16),
              labelTextStyle: WidgetStatePropertyAll<TextStyle>(
                TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: p.ink2),
              ),
              iconTheme: WidgetStatePropertyAll<IconThemeData>(IconThemeData(color: p.ink2, size: 22)),
            ),
            child: NavigationBar(
              height: 64,
              selectedIndex: _index,
              onDestinationSelected: (int i) => setState(() => _index = i),
              destinations: <Widget>[
                NavigationDestination(icon: const Icon(Icons.grid_view_rounded), label: t.overview),
                NavigationDestination(icon: const Icon(Icons.people_alt_outlined), label: t.users),
                NavigationDestination(icon: const Icon(Icons.system_update_alt_rounded), label: t.releases),
                NavigationDestination(icon: const Icon(Icons.insights_rounded), label: t.analytics),
                NavigationDestination(icon: const Icon(Icons.tune_rounded), label: t.settings),
                NavigationDestination(icon: const Icon(Icons.history_rounded), label: t.activity),
              ],
            ),
          ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The navy header every screen starts with: the same card language as the app.
class _Header extends StatelessWidget {
  const _Header({required this.p, required this.title, required this.sub, required this.t});
  final Palette p;
  final String title;
  final String sub;
  final T t;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        // The brand navy, not the accent: the accent belongs to what is
        // actionable on the screen, and the header is the product's own colour
        // in both themes.
        gradient: const LinearGradient(
          begin: Alignment(-0.6, -1),
          end: Alignment(0.6, 1),
          colors: <Color>[kDeepAnchor, kNavy],
        ),
        borderRadius: BorderRadius.circular(Radii.hero),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.chip),
            child: Image.asset('assets/icon.png', width: 40, height: 40),
          ),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.p, required this.child, this.padding = const EdgeInsets.all(Space.s4)});
  final Palette p;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.ring),
      ),
      child: child,
    );
  }
}

Widget _bar(Palette p, double w, {double h = 10}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: p.ring, borderRadius: BorderRadius.circular(h / 2)),
    );

class _Overview extends StatefulWidget {
  const _Overview({required this.p, required this.t, this.load});
  final Palette p;
  final T t;
  final Future<OverviewData> Function()? load;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  OverviewData? _data;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final Future<OverviewData> Function()? load = widget.load;
    if (load == null) return;
    _loading = true;
    load().then((OverviewData d) {
      if (mounted) setState(() { _data = d; _loading = false; });
    });
  }

  /// A figure the server answered, or a dash. Never a made-up zero.
  String _num(int? v, T t) {
    if (v == null) return t.dash();
    // A count of zero is a word in Arabic: Arabic-Indic zero is a dot and
    // reads as a stray bullet at this size.
    if (t.ar && v == 0) return t.nobody;
    return localizeDigits('$v', ar: t.ar);
  }

  String _release(T t) {
    final OverviewData? d = _data;
    if (d?.releaseName == null) return t.dash();
    // A version string is an identifier, not a quantity: Latin digits in both
    // languages, and the bidi algorithm handles its direction.
    // One LTR token: a parenthesised code reorders under bidi and reads as a
    // bug in Arabic. "0.3.82+195" stays in one piece in both languages.
    final String code = d!.releaseCode == null ? '' : '+${d.releaseCode}';
    return '${d.releaseName}$code';
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final T t = widget.t;
    final List<List<String>> stats = <List<String>>[
      <String>[t.usersStat, _num(_data?.users, t)],
      <String>[t.activeToday, _num(_data?.activeToday, t)],
      <String>[t.joinedToday, _num(_data?.joinedToday, t)],
      <String>[t.currentRelease, _release(t)],
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        _Header(p: p, title: t.overview, sub: 'Moneyday Admin', t: t),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          // The card hugs its content: the label and the number sit together
          // and the card is only as tall as they need, at 364 and at laptop
          // width. A fixed aspect ratio stretched the phone's row into two
          // mostly-empty boxes on a wide screen.
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final double gap = Space.s3;
              final double w = (c.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: <Widget>[
                  for (final List<String> s in stats)
                    SizedBox(
                      width: w,
                      child: _Card(
                        p: p,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Align(
                              alignment: t.ar ? Alignment.centerRight : Alignment.centerLeft,
                              child: Text(s[0], style: TextStyle(color: p.ink2, fontSize: 12.5)),
                            ),
                            const SizedBox(height: Space.s2),
                            Align(
                              alignment: t.ar ? Alignment.centerRight : Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: t.ar ? Alignment.centerRight : Alignment.centerLeft,
                                child: Text(s[1],
                                    maxLines: 1,
                                    style: TextStyle(
                                        color: p.ink, fontSize: 26, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (_data?.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: _Card(
              p: p,
              child: Text(_data!.error!, style: TextStyle(color: p.neg, fontSize: 12.5, height: 1.5)),
            ),
          )
        else if (widget.load != null && _loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: _Card(
              p: p,
              child: Text(t.reading, style: TextStyle(color: p.ink3, fontSize: 12.5)),
            ),
          )
        else if (widget.load == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: _Card(
              p: p,
              child: Text(t.notConnected, style: TextStyle(color: p.ink2, fontSize: 12.5, height: 1.5)),
            ),
          ),
      ],
    );
  }
}

class _Users extends StatelessWidget {
  const _Users({required this.p, required this.t});
  final Palette p;
  final T t;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        _Header(p: p, title: t.users, sub: '', t: t),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: _Card(
            p: p,
            padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s3),
            child: Row(
              children: <Widget>[
                Icon(Icons.search_rounded, size: 18, color: p.ink3),
                const SizedBox(width: Space.s2),
                Text(t.searchUsers, style: TextStyle(color: p.ink3, fontSize: 13)),
              ],
            ),
          ),
        ),
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: _Card(
              p: p,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(color: p.surface2, shape: BoxShape.circle, border: Border.all(color: p.ring)),
                  ),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[_bar(p, 120), const SizedBox(height: 8), _bar(p, 80, h: 8)],
                    ),
                  ),
                  _bar(p, 34, h: 8),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Releases extends StatelessWidget {
  const _Releases({required this.p, required this.t});
  final Palette p;
  final T t;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        _Header(p: p, title: t.releases, sub: '', t: t),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: _Card(
            p: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.noRelease, style: TextStyle(color: p.ink, fontSize: 15, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: null,
              style: FilledButton.styleFrom(
                backgroundColor: kAccent,
                disabledBackgroundColor: p.surface2,
                disabledForegroundColor: p.ink3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.tile)),
              ),
              child: Text(t.publish, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Settings extends StatelessWidget {
  const _Settings({required this.p, required this.t});
  final Palette p;
  final T t;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, {bool on = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: TextStyle(color: p.ink, fontSize: 14))),
              Switch(value: on, onChanged: null),
            ],
          ),
        );
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        _Header(p: p, title: t.settings, sub: '', t: t),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: _Card(
            p: p,
            child: Column(
              children: <Widget>[
                row(t.maintenance),
                Divider(color: p.ring, height: 1),
                row(t.banner),
                Divider(color: p.ring, height: 1),
                row(t.signups, on: true),
                Divider(color: p.ring, height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s2),
                  child: Row(
                    children: <Widget>[
                      Expanded(child: Text(t.minCode, style: TextStyle(color: p.ink, fontSize: 14))),
                      Text(t.dash(),
                          textDirection: t.dir,
                          style: TextStyle(color: p.ink2, fontSize: 14)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({required this.p, required this.t});
  final Palette p;
  final T t;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        _Header(p: p, title: t.activity, sub: '', t: t),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: _Card(
            p: p,
            child: Text(t.nothingYet, style: TextStyle(color: p.ink2, fontSize: 12.5)),
          ),
        ),
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: _Card(
              p: p,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 8, height: 8,
                    decoration: BoxDecoration(color: kAccent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: Space.s3),
                  Expanded(child: _bar(p, 140)),
                  _bar(p, 40, h: 8),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
