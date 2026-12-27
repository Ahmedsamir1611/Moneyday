import 'dart:async';

import 'package:flutter/material.dart';

import 'data/store.dart';
import 'design/components.dart';
import 'design/theme.dart';
import 'design/docked_bar.dart';
import 'design/trial_bar.dart';
import 'design/tokens.dart';
import 'i18n/strings.dart';
import 'screens/accounts_screen.dart';
import 'screens/activity_screen.dart';
import 'screens/analysis_screen.dart';
import 'screens/bills_screen.dart';
import 'screens/entry_page.dart';
import 'screens/budget_screen.dart';
import 'screens/home_screen_b.dart';

/// The app shell: canvas, the six-tab dock, and the screens behind it.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.store,
    required this.palette,
    required this.strings,
    this.initialTab = 0,
  });
  final MoneyStore store;
  final Palette palette;
  final MoneyStrings strings;
  final int initialTab;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  /// Ends the "the list is moving" state a moment after the last scroll event.
  /// A wheel or a flick does not always deliver an end notification, and a
  /// button that never comes back is worse than one that sits over a row.
  Timer? _scrollSettle;
  late int _tab = widget.initialTab;

  /// Which side the incoming screen slides in from: set on every tab change.
  double _tabFromX = 0.07;

  /// Replays on every tab change. The stack itself never moves in the tree, so
  /// each tab keeps its scroll position; only the fade and the small rise run.
  late final AnimationController _tabIn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  void _goTo(int i) {
    if (i == _tab) return;
    // The new screen arrives from the side he moved towards, so the bar reads
    // as travel between screens rather than as a swap of one for another.
    setState(() {
      _tabFromX = i > _tab ? 0.07 : -0.07;
      _tab = i;
    });
    _tabIn.forward(from: 0);
  }

  @override
  void dispose() {
    _scrollSettle?.cancel();
    _tabIn.dispose();
    super.dispose();
  }

  /// Pull-to-refresh, on every screen that shows account data. It reads the
  /// account and redraws; a failure is said in the account's own words instead
  /// of leaving him with a screen that looks synced when it is not.
  Future<void> _pullFromAccount() async {
    final String? error = await widget.store.refreshFromAccount();
    if (!mounted) return;
    final MoneyStrings t = MoneyStrings(widget.store.uiLang);
    if (error != null) {
      widget.store.showToast(error);
      return;
    }
    // A pull that leaves a write still on its way stays quiet: "synced" over a
    // row that has not reached the account is the contradiction he asked to
    // stop, and a row going up says nothing at all.
    if (widget.store.pendingWrites > 0 || widget.store.refusedWrites > 0) {
      return;
    }
    final DateTime? at = widget.store.lastSyncedAt;
    widget.store.showToast(t.syncedAt(at));
  }

  @override
  Widget build(BuildContext context) {
    // The shell listens to the store itself, so a theme or language change
    // repaints this screen even while a sheet is open above it. Waiting on the
    // root to rebuild leaves the sheet in one theme and the page in another.
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, Widget? _) => _build(context),
    );
  }

  /// The one unmissable state for a phone that could not write its own copy.
  ///
  /// It says what happened, in his language, and offers the only thing that can
  /// fix it. It is not a toast: a toast is gone in three seconds and he would be
  /// back to a screen of rows that look saved. This stays until a save lands.
  Widget _saveFailedBanner(Palette p, MoneyStrings t) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.page, 8, Space.page, 0),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: p.neg.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.neg.withValues(alpha: 0.45)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Text(
                  t.notSavedOnPhone,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink,
                    height: 1.35,
                    tracking: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => widget.store.retrySave(),
                child: Text(
                  t.retrySave,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w700,
                    color: p.neg,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final Palette palette = widget.store.lightTheme
        ? Palette.light
        : Palette.dark;
    final MoneyStrings t = MoneyStrings(widget.store.uiLang);
    return MoneyScope(
      palette: palette,
      strings: t,
      rtl: t.ar,
      store: widget.store,
      child: Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: CanvasBackground(
            spec: palette.canvasSpec,
            child: Column(
              children: <Widget>[
                // Above every screen, and only while it is true: the phone
                // could not write its own copy. It sits in the column rather
                // than floating over a screen, so nothing is covered and the
                // layout closes the gap when a save lands.
                if (widget.store.saveFailed)
                  _saveFailedBanner(palette, t),
                // The trial's one line, above every screen and under the status
                // bar. It is in the column rather than floating over a page, so
                // it never covers a row and the layout closes the gap the
                // moment the person has an account.
                if (widget.store.trial)
                  SafeArea(
                    bottom: false,
                    child: TrialBar(
                      palette: palette,
                      strings: t,
                      onTap: () => showTrialNotice(
                        context,
                        store: widget.store,
                        p: palette,
                        t: t,
                      ),
                    ),
                  ),
                // Quiet, always there: which mode he is in, above every screen
                // rather than floating over one of its rows.
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: FadeTransition(
                          opacity: CurvedAnimation(
                            parent: _tabIn,
                            curve: Curves.easeOutCubic,
                          ),
                          child: SlideTransition(
                            position:
                                Tween<Offset>(
                                  begin: Offset(_tabFromX, 0.01),
                                  end: Offset.zero,
                                ).animate(
                                  CurvedAnimation(
                                    parent: _tabIn,
                                    curve: Curves.easeOutCubic,
                                  ),
                                ),
                            // Pull down anywhere in the app and it reads the
                            // account again. The account is the truth, so a
                            // pull never writes and never invents anything; it
                            // only redraws the screen from what the server
                            // holds.
                            child: NotificationListener<ScrollNotification>(
                              // The add button steps aside while a list moves.
                              onNotification: (ScrollNotification n) {
                                if (n.depth != 0) return false;
                                listScrolling.value = true;
                                _scrollSettle?.cancel();
                                _scrollSettle = Timer(
                                  const Duration(milliseconds: 320),
                                  () => listScrolling.value = false,
                                );
                                return false;
                              },
                              child: RefreshIndicator(
                                color: kAccent,
                                backgroundColor: palette.surface,
                                notificationPredicate: (ScrollNotification n) =>
                                    n.depth == 0,
                                onRefresh: _pullFromAccount,
                                // The screens run the full height, behind the
                                // floating pill: nothing is painted between
                                // them and it, so the page shows through around
                                // it. Each screen leaves the pill's own height
                                // at the end of its scroll instead.
                                child: IndexedStack(
                                  index: _tab,
                                  children: <Widget>[
                                    HomeScreenB(
                                      store: widget.store,
                                      onOpenActivity: () => _goTo(1),
                                      onSelectTab: _goTo,
                                    ),
                                    ActivityScreen(store: widget.store),
                                    AnalysisScreen(store: widget.store),
                                    BillsScreen(store: widget.store),
                                    BudgetScreen(store: widget.store),
                                    AccountsScreen(store: widget.store),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Add lives above the dock on the trailing edge, so it mirrors
                      // in Arabic and no screen needs its own add button.
                      PositionedDirectional(
                        end: 18,
                        bottom: 90 + bottomInset(context),
                        // The Builder puts the tap handler under the scope the Shell
                        // itself provides; the Shell's own context sits above it.
                        child: Builder(
                          builder: (BuildContext c) =>
                              ValueListenableBuilder<bool>(
                                valueListenable: dockedBarVisible,
                                builder: (BuildContext c, bool barUp, Widget? _) {
                                  // Nothing at the bottom but the bar itself while it is
                                  // up: the button is removed, not moved and not dimmed.
                                  if (barUp) return const SizedBox.shrink();
                                  // A sheet or a page above this one owns the
                                  // screen: the button is not part of that
                                  // screen and must not float over its content.
                                  final ModalRoute<dynamic>? route =
                                      ModalRoute.of(c);
                                  if (route != null && !route.isCurrent) {
                                    return const SizedBox.shrink();
                                  }
                                  // Out of the way while a list is moving,
                                  // back the moment it stops: content never
                                  // has to clear a button that is not there.
                                  return ValueListenableBuilder<bool>(
                                    valueListenable: listScrolling,
                                    builder:
                                        (
                                          BuildContext c,
                                          bool moving,
                                          Widget? _,
                                        ) {
                                          // It leaves and returns with
                                          // movement rather than blinking out:
                                          // a button that vanishes reads as a
                                          // glitch, and one that slides away
                                          // reads as the list taking the screen.
                                          return AnimatedSlide(
                                            offset: moving
                                                ? const Offset(0, 0.6)
                                                : Offset.zero,
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            child: AnimatedOpacity(
                                              opacity: moving ? 0 : 1,
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                              child: IgnorePointer(
                                                ignoring: moving,
                                                child: Semantics(
                                                  button: true,
                                                  label: t.addTitle,
                                                  child: GestureDetector(
                                                    onTap: () => showEntryPage(
                                                      c,
                                                      store: widget.store,
                                                    ),
                                                    behavior:
                                                        HitTestBehavior.opaque,
                                                    child: Container(
                                                      width: 56,
                                                      height: 56,
                                                      alignment:
                                                          Alignment.center,
                                                      decoration: BoxDecoration(
                                                        color: kAccent,
                                                        shape: BoxShape.circle,
                                                        boxShadow: <BoxShadow>[
                                                          BoxShadow(
                                                            color: palette
                                                                .accentBloom,
                                                            blurRadius: 24,
                                                            spreadRadius: -6,
                                                            offset:
                                                                const Offset(
                                                                  0,
                                                                  8,
                                                                ),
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
                                            ),
                                          );
                                        },
                                  );
                                },
                              ),
                        ),
                      ),
                      Dock(
                        labels: <String>[
                          t.home,
                          t.activity,
                          t.analysis,
                          t.bills,
                          t.budgets,
                          t.accounts,
                        ],
                        icons: const <IconData>[
                          Icons.home_rounded,
                          Icons.receipt_long_rounded,
                          Icons.insights_rounded,
                          Icons.calendar_month_rounded,
                          // Budget: a circle with a quarter missing - a limit
                          // being spent, not a piggy bank.
                          Icons.data_usage_rounded,
                          Icons.account_balance_wallet_rounded,
                        ],
                        index: _tab,
                        onChanged: _goTo,
                      ),
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: widget.store,
                          builder: (BuildContext c, Widget? _) =>
                              ToastPill(message: widget.store.toast),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The mode marker: a small pill above the dock. It never moves, never needs a
/// tap, and reads the same on every screen.
