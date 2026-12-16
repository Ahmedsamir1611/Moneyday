import 'package:flutter/material.dart';
import 'data/store.dart';
import 'design/components.dart';
import 'design/theme.dart';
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
  const Shell({super.key, required this.store, required this.palette, required this.strings, this.initialTab = 0});
  final MoneyStore store;
  final Palette palette;
  final MoneyStrings strings;
  final int initialTab;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  late int _tab = widget.initialTab;

  /// Replays on every tab change. The stack itself never moves in the tree, so
  /// each tab keeps its scroll position; only the fade and the small rise run.
  late final AnimationController _tabIn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  void _goTo(int i) {
    if (i == _tab) return;
    setState(() => _tab = i);
    _tabIn.forward(from: 0);
  }

  @override
  void dispose() {
    _tabIn.dispose();
    super.dispose();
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

  Widget _build(BuildContext context) {
    final Palette palette = widget.store.lightTheme ? Palette.light : Palette.dark;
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
                // Quiet, always there: which mode he is in, above every screen
                // rather than floating over one of its rows.
                if (widget.store.guest || widget.store.pendingCount > 0) ...<Widget>[
                  SizedBox(height: MediaQuery.paddingOf(context).top),
                  _SessionMarker(store: widget.store, palette: palette, strings: t),
                ],
                Expanded(
                  child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: FadeTransition(
                    opacity: CurvedAnimation(parent: _tabIn, curve: Curves.easeOutCubic),
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0, 0.018), end: Offset.zero)
                          .animate(CurvedAnimation(parent: _tabIn, curve: Curves.easeOutCubic)),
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
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 156,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: <Color>[
                            palette.canvas,
                            palette.canvas.withValues(alpha: 0.62),
                            palette.canvas.withValues(alpha: 0),
                          ],
                          stops: const <double>[0, 0.42, 1],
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
                    builder: (BuildContext c) => GestureDetector(
                    onTap: () => showEntryPage(c, store: widget.store),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kAccent,
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: palette.accentBloom, blurRadius: 24, spreadRadius: -6, offset: const Offset(0, 8)),
                        ],
                      ),
                      child: const Icon(Icons.add_rounded, size: 26, color: Colors.white),
                    ),
                    ),
                  ),
                ),
                Dock(
                  labels: <String>[t.home, t.activity, t.analysis, t.bills, t.budgets, t.accounts],
                  icons: const <IconData>[
                    Icons.home_rounded,
                    Icons.receipt_long_rounded,
                    Icons.insights_rounded,
                    Icons.calendar_month_rounded,
                    Icons.savings_rounded,
                    Icons.account_balance_wallet_rounded,
                  ],
                  index: _tab,
                  onChanged: _goTo,
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: widget.store,
                    builder: (BuildContext c, Widget? _) => ToastPill(message: widget.store.toast),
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
class _SessionMarker extends StatelessWidget {
  const _SessionMarker({required this.store, required this.palette, required this.strings});

  final MoneyStore store;
  final Palette palette;
  final MoneyStrings strings;

  @override
  Widget build(BuildContext context) {
    final String label = store.guest ? strings.guestBadge : strings.guestPending(store.pendingCount);
    final bool held = !store.guest && store.pendingCount > 0 && !store.pendingDismissed;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(Space.page, 6, Space.page, held ? 8 : 7),
      decoration: BoxDecoration(
        color: palette.surface2,
        border: Border(bottom: BorderSide(color: palette.ring)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: palette.ink3, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(palette, size: 10.5, w: FontWeight.w600, color: palette.ink3, height: 1.2, tracking: 0)),
              ),
            ],
          ),
          // The banner is the thing that resolves it: one action moves the
          // entries into the ledger, the other puts the banner away and leaves
          // them on the phone, still reachable from Settings.
          if (held) ...<Widget>[
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                _bannerAction(context, strings.importLabel, true),
                const SizedBox(width: 8),
                _bannerAction(context, strings.dismissLabel, false),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _bannerAction(BuildContext context, String label, bool primary) {
    return GestureDetector(
      onTap: () async {
        if (!primary) {
          store.dismissPending();
          return;
        }
        final int moved = await store.importPending();
        if (context.mounted) store.showToast(strings.importedCount(moved));
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: primary ? kAccent : palette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: primary ? kAccent : palette.ring),
        ),
        child: Text(label,
            style: MoneyText.base(palette,
                size: 10.5, w: FontWeight.w700, color: primary ? Colors.white : palette.ink2, height: 1.1, tracking: 0)),
      ),
    );
  }
}
