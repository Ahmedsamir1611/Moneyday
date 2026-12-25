import 'package:flutter/material.dart';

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

  String get usersStat => ar ? 'المستخدمون' : 'Users';
  String get activeToday => ar ? 'نشِط اليوم' : 'Active today';
  String get entriesToday => ar ? 'حركات اليوم' : 'Entries today';
  String get currentRelease => ar ? 'الإصدار الحالي' : 'Current release';
  String get notConnected => ar
      ? 'الشاشة جاهزة، والبيانات لسه. مفيش أي رقم هنا متخترع.'
      : 'The screen is built; the data is not wired yet. Nothing here is invented.';
  String get searchUsers => ar ? 'ابحث بالاسم أو الإيميل' : 'Search by name or email';
  String get publish => ar ? 'نشر تحديث' : 'Publish update';
  String get maintenance => ar ? 'وضع الصيانة' : 'Maintenance mode';
  String get banner => ar ? 'شريط الإعلان' : 'Announcement strip';
  String get signups => ar ? 'فتح التسجيل' : 'Signups open';
  String get minCode => ar ? 'أقل إصدار مدعوم' : 'Minimum supported code';
  String get noRelease => ar ? 'مفيش إصدار منشور' : 'No release published';
  String get nothingYet => ar ? 'مفيش حركة بعد' : 'Nothing recorded yet';
  String get signIn => ar ? 'تسجيل الدخول بجوجل' : 'Sign in with Google';
  String get signOut => ar ? 'تسجيل الخروج' : 'Sign out';
  String get gateBody => ar
      ? 'الدخول بحساب المدير بس. الباقي بيشوف رسالة إن الحساب مش مدير.'
      : 'Only the admin account gets in. Anyone else sees a plain message and nothing more.';
  String get checkingAccount => ar ? 'بأتأكد من الحساب...' : 'Checking the account...';
  String get notAdminTitle => ar ? 'الحساب ده مش مدير' : 'This account is not an admin';
  String get notAdminBody => ar
      ? 'مفيش حاجة تانية هنا. لو المفروض يكون لك صلاحية، كلّم صاحب التطبيق.'
      : 'There is nothing else here. If this account should have access, ask the app owner.';

  String dash() => ar ? '—' : '—';

  /// A dash and a figure carry no direction of their own, so a Text holding one
  /// takes the paragraph direction from here rather than resolving to LTR and
  /// sitting on the wrong edge in Arabic.
  TextDirection get dir => ar ? TextDirection.rtl : TextDirection.ltr;
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.ar, this.initialIndex = 0});
  final bool ar;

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
      _Overview(p: p, t: t),
      _Users(p: p, t: t),
      _Releases(p: p, t: t),
      _Settings(p: p, t: t),
      _Activity(p: p, t: t),
    ];

    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(bottom: false, child: screens[_index]),
        bottomNavigationBar: Container(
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
                NavigationDestination(icon: const Icon(Icons.tune_rounded), label: t.settings),
                NavigationDestination(icon: const Icon(Icons.history_rounded), label: t.activity),
              ],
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

class _Overview extends StatelessWidget {
  const _Overview({required this.p, required this.t});
  final Palette p;
  final T t;

  @override
  Widget build(BuildContext context) {
    final List<List<String>> stats = <List<String>>[
      <String>[t.usersStat, t.dash()],
      <String>[t.activeToday, t.dash()],
      <String>[t.entriesToday, t.dash()],
      <String>[t.currentRelease, t.dash()],
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        _Header(p: p, title: t.overview, sub: 'Moneyday Admin', t: t),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: Space.s3,
            crossAxisSpacing: Space.s3,
            childAspectRatio: 1.55,
            children: <Widget>[
              for (final List<String> s in stats)
                _Card(
                  p: p,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Align(
                        alignment: t.ar ? Alignment.centerRight : Alignment.centerLeft,
                        child: Text(s[0], style: TextStyle(color: p.ink2, fontSize: 12.5)),
                      ),
                      Align(
                        alignment: t.ar ? Alignment.centerRight : Alignment.centerLeft,
                        child: Text(s[1],
                            style: TextStyle(color: p.ink, fontSize: 26, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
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
