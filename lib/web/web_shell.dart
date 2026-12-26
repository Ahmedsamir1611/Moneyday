import 'dart:async';

import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/store.dart';
import '../design/components.dart';
import '../design/privacy.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../screens/entry_page.dart';
import '../shell.dart';
import 'web_accounts.dart';
import 'web_activity.dart';
import 'web_analysis.dart';
import 'web_bills.dart';
import 'web_budgets.dart';
import 'web_dock.dart';
import 'web_frame.dart';
import 'web_home.dart';

/// The web shell: the same six screens, the same store, laid out for a window
/// instead of a phone. The dock stands on its side and floats off the leading
/// edge.
///
/// A window narrower than the dock switch is a phone, and a phone gets the
/// app's own shell rather than a web layout that only looks like it. Every
/// screen below that width - the header that carries the page title and
/// nothing else, the period row with its two arrows, the four coloured action
/// buttons, the where-it-went rows and the floating dock - is drawn by the
/// same widgets the Android build draws, so the web on a phone cannot drift
/// from the app again. The desktop above that width keeps the web layout.
class WebShell extends StatefulWidget {
  const WebShell({super.key, required this.store, this.initialTab = 0});

  final MoneyStore store;
  final int initialTab;

  @override
  State<WebShell> createState() => _WebShellState();
}

class _WebShellState extends State<WebShell> with SingleTickerProviderStateMixin {
  late int _tab = widget.initialTab;
  StreamSubscription<AuthState>? _auth;
  double _fromX = 0.03;
  Timer? _scrollSettle;

  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    // A browser restores its session, and fetches the profile row, after the
    // first frame. Both land in the store rather than through a screen, so the
    // shell listens for them: without this the avatar and the address sat
    // empty until something else happened to repaint the page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.store.refreshIdentity();
    });
    try {
      _auth = Supabase.instance.client.auth.onAuthStateChange.listen((
        AuthState _,
      ) {
        widget.store.refreshIdentity();
      });
    } catch (_) {
      // No client: guest mode, and there is no identity to wait for.
    }
  }

  @override
  void dispose() {
    _auth?.cancel();
    _scrollSettle?.cancel();
    _in.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    if (i == _tab) return;
    setState(() {
      _fromX = i > _tab ? 0.03 : -0.03;
      _tab = i;
    });
    _in.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    // The eye repaints the whole shell: it changes what every screen shows.
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.store,
        FiguresPrivacy.hidden,
      ]),
      builder: (BuildContext context, Widget? _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    // Below the dock switch this is a phone, and the phone's own shell is what
    // a phone should see: the app, not an imitation of it. This is the whole
    // of the difference the phone-width web had - a wordmark header with an
    // Export pill, no period row, and the four actions as a 2x2 card - and it
    // is closed by not having a second layout to keep in step at all. Export
    // stays in Settings -> Reports, where the app keeps it, on every width.
    if (MediaQuery.sizeOf(context).width < kWebDockSwitch) {
      return Shell(
        store: widget.store,
        palette: widget.store.lightTheme ? Palette.light : Palette.dark,
        strings: MoneyStrings(widget.store.uiLang),
        initialTab: _tab,
      );
    }
    final Palette p = widget.store.lightTheme ? Palette.light : Palette.dark;
    final MoneyStrings t = MoneyStrings(widget.store.uiLang);
    return MoneyScope(
      palette: p,
      strings: t,
      rtl: t.ar,
      store: widget.store,
      child: Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: CanvasBackground(
            spec: p.canvasSpec,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final bool wide = c.maxWidth >= kWebDockSwitch;
                final List<String> labels = <String>[
                  t.home,
                  t.activity,
                  t.analysis,
                  t.bills,
                  t.budgets,
                  t.accounts,
                ];
                const List<IconData> icons = <IconData>[
                  Icons.home_rounded,
                  Icons.receipt_long_rounded,
                  Icons.insights_rounded,
                  Icons.calendar_month_rounded,
                  Icons.data_usage_rounded,
                  Icons.account_balance_wallet_rounded,
                ];
                return Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: FadeTransition(
                        opacity: CurvedAnimation(
                          parent: _in,
                          curve: Curves.easeOutCubic,
                        ),
                        child: SlideTransition(
                          position:
                              Tween<Offset>(
                                begin: Offset(_fromX, 0),
                                end: Offset.zero,
                              ).animate(
                                CurvedAnimation(
                                  parent: _in,
                                  curve: Curves.easeOutCubic,
                                ),
                              ),
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (ScrollNotification n) {
                              if (n.depth != 0) return false;
                              _scrollSettle?.cancel();
                              _scrollSettle = Timer(
                                const Duration(milliseconds: 320),
                                () {},
                              );
                              return false;
                            },
                            child: IndexedStack(
                              index: _tab,
                              children: <Widget>[
                                WebHome(
                                  store: widget.store,
                                  onOpenActivity: () => _goTo(1),
                                  onOpenBills: () => _goTo(3),
                                  onOpenBudgets: () => _goTo(4),
                                  onOpenAccounts: () => _goTo(5),
                                  onSelectTab: _goTo,
                                ),
                                WebActivity(store: widget.store),
                                WebAnalysis(store: widget.store),
                                WebBills(store: widget.store),
                                WebBudgets(store: widget.store),
                                WebAccounts(store: widget.store),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (wide)
                      PositionedDirectional(
                        start: 30,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: WebDock(
                            labels: labels,
                            icons: icons,
                            index: _tab,
                            onChanged: _goTo,
                            onAdd: () =>
                                showEntryPage(context, store: widget.store),
                            addLabel: t.addTitle,
                          ),
                        ),
                      )
                    else
                      Dock(
                        labels: labels,
                        icons: icons,
                        index: _tab,
                        onChanged: _goTo,
                      ),
                    if (!wide)
                      PositionedDirectional(
                        end: 18,
                        bottom: 90 + bottomInset(context),
                        child: Builder(
                          builder: (BuildContext c) => GestureDetector(
                            onTap: () =>
                                showEntryPage(c, store: widget.store),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 56,
                              height: 56,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: kAccent,
                                shape: BoxShape.circle,
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: p.accentBloom,
                                    blurRadius: 24,
                                    spreadRadius: -6,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                size: 26,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: widget.store,
                          builder: (BuildContext c, Widget? _) =>
                              ToastPill(message: widget.store.toast),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
