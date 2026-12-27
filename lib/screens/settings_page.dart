import 'dart:async';

import '../data/reminders.dart';
import '../design/motion.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/backup_doc.dart';
import '../data/report_excel.dart';
import '../data/report_pdf.dart';
import '../data/text_save.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/applock.dart';
import '../data/file_pick.dart';
import '../data/startup_trace.dart';
import '../data/store.dart';
import '../data/version.dart';
import '../design/account_state.dart';
import '../design/components.dart';
import 'profile_page.dart';
import 'assistant_page.dart';
import 'category_tree_page.dart';
import '../design/theme.dart';
import 'lock_setup.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';

/// The gear's page. Laid out to be opened rather than filled in: what it looks
/// like first, then where the data goes. Every row here does something.
Future<void> showSettingsPage(
  BuildContext context, {
  required MoneyStore store,
}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        // A settings page is a column, not a canvas: on the web it is held to
        // a reading width in the middle of the window instead of stretching
        // every row across the desk.
        child: kIsWeb
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: _SettingsPage(store: store),
                ),
              )
            : _SettingsPage(store: store),
      ),
    ),
  );
}

/// The gear itself, so every tab's bar carries the same one.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, required this.store});
  final MoneyStore store;

  @override
  Widget build(BuildContext context) {
    return PillButton(
      icon: Icons.settings_rounded,
      semanticLabel: MoneyStrings(store.uiLang).optionsTitle,
      onTap: () => showSettingsPage(context, store: store),
    );
  }
}

class _SettingsPage extends StatefulWidget {
  const _SettingsPage({required this.store});
  final MoneyStore store;

  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    if (reviewIdentity) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showProfilePage(context, store: widget.store);
      });
    }
    // Review hook: ?locksetup=1 opens the passcode sheet, and
    // `=confirm` / `=mismatch` walk it to its second entry.
    final String ls = Uri.base.queryParameters['locksetup'] ?? '';
    if (ls.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showLockSetup(
          context,
          palette: widget.store.lightTheme ? Palette.light : Palette.dark,
          strings: MoneyStrings(widget.store.uiLang),
          review: ls,
        );
      });
    }
    // Review hook: ?categories=1 opens the category tree.
    if (Uri.base.queryParameters['categories'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showCategoryTree(context, widget.store);
      });
    }
    WidgetsBinding.instance.addObserver(this);
    Reminders.refresh().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// Coming back from the system settings page: the grant may have changed
  /// while the app was in the background, so the block re-reads it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    Reminders.refresh().then((_) {
      if (mounted) setState(() {});
    });
  }

  Timer? _timer;

  MoneyStore get store => widget.store;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Picking the file and reading it, without a sheet around it: the card on
  /// the page is where a restore starts now.
  Future<void> _restoreFromFile(Palette p, MoneyStrings t) async {
    if (!canPickText) {
      store.showToast(t.backupNotOne);
      return;
    }
    final PickedText got = await pickText();
    if (!mounted || got.cancelled) return;
    if (!got.ok) {
      store.showToast(t.backupPickFailed(got.error));
      return;
    }
    final BackupRead read = readBackupJson(got.text);
    if (!read.ok) {
      final BackupRefusal why = read.refusal!;
      store.showToast(
        why.reason == 'newer'
            ? t.backupFromNewer(read.writtenBy)
            : (why.reason == 'broken' ? t.backupBroken : t.backupNotOne),
      );
      return;
    }
    await _restoreBackupFile(read, got.name);
  }

  /// A restore replaces the ledger, and it says so before it does.
  Future<void> _restoreBackupFile(BackupRead read, String filename) async {
    final MoneyStrings t = MoneyStrings(store.uiLang);
    final Palette p = store.lightTheme ? Palette.light : Palette.dark;
    bool go = false;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.panel),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.backupRestoreTitle,
                  style: MoneyText.base(
                    p,
                    size: 15,
                    w: FontWeight.w700,
                    height: 1.25,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  t.backupRestoreBody(filename),
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink2,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 8),
                // The size of what it replaces, in figures. A restore is a
                // decision, and a decision without the numbers is a guess.
                Text(
                  t.backupContents(
                    read.data!.accounts.length,
                    read.data!.entries.length,
                  ),
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w700,
                    color: p.ink,
                    height: 1.3,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _action(p, t.cancel, () {
                        Navigator.of(ctx).pop();
                      }),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _action(p, t.backupRestoreGo, () {
                        go = true;
                        Navigator.of(ctx).pop();
                      }, solid: true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!go) return;
    await store.restoreBackup(read.data!);
    if (!mounted) return;
    store.showToast(t.backupRestored);
  }

  Future<void> _exportBackup() async {
    final String json = backupJson(store.data);
    final DateTime now = DateTime.now();
    final String filename =
        'moneyday-backup-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.json';
    final String path = await saveText(filename, json);
    if (!mounted) return;
    await _savedDialog(filename: filename, path: path);
  }

  Future<void> _savedDialog({
    required String filename,
    required String path,
  }) async {
    final MoneyStrings t = MoneyStrings(store.uiLang);
    final Palette p = store.lightTheme ? Palette.light : Palette.dark;
    final bool ok = path.isNotEmpty;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.panel),
              border: Border.all(
                color: ok ? p.ring : p.neg.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      ok
                          ? Icons.check_circle_rounded
                          : Icons.error_outline_rounded,
                      size: 18,
                      color: ok ? p.pos : p.neg,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ok
                            ? (kTextCanOpen
                                  ? t.backupSavedTitle
                                  : t.backupHandedTitle)
                            : t.backupCouldNotSave,
                        style: MoneyText.base(
                          p,
                          size: 14.5,
                          w: FontWeight.w700,
                          height: 1.25,
                          tracking: -0.01,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (ok)
                  Text(
                    filename,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink3,
                      height: 1.35,
                      tracking: 0,
                    ),
                  )
                else
                  Text(
                    t.backupFailedBody,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink2,
                      height: 1.4,
                      tracking: 0,
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    if (ok && kTextCanOpen) ...<Widget>[
                      Expanded(
                        child: _dialogButton(p, t.shareLabel, () async {
                          final String outcome = await shareText(path);
                          if (!mounted) return;
                          Navigator.of(ctx).pop();
                          if (outcome != 'shared') {
                            store.showToast(
                              outcome == 'dismissed'
                                  ? t.backupNotShared
                                  : t.backupUnavailable,
                            );
                          }
                        }, solid: true),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _dialogButton(p, t.openFileLabel, () async {
                          await openSavedFile(path);
                          if (mounted) Navigator.of(ctx).pop();
                        }),
                      ),
                    ] else
                      Expanded(
                        child: _dialogButton(
                          p,
                          t.closeLabel,
                          () => Navigator.of(ctx).pop(),
                          solid: ok,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialogButton(
    Palette p,
    String label,
    VoidCallback onTap, {
    bool solid = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: solid ? kAccent : p.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: solid ? kAccent : p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12.5,
            w: FontWeight.w700,
            color: solid ? Colors.white : p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext ctx, Widget? _) {
        final Palette palette = store.lightTheme ? Palette.light : Palette.dark;
        final MoneyStrings strings = MoneyStrings(store.uiLang);
        return Directionality(
          textDirection: strings.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CanvasBackground(
              spec: palette.canvasSpec,
              child: MoneyScope(
                palette: palette,
                strings: strings,
                rtl: strings.ar,
                store: store,
                child: _body(palette, strings, context),
              ),
            ),
          ),
        );
      },
    );
  }

  /// When the copy was made, as a date he reads: the month by its name, the
  /// way every other date in this app is written. A numeric date inside an
  /// Arabic sentence reorders itself into "04:12 19/12/2026" and reads as
  /// neither the time nor the date.

  Widget _body(Palette p, MoneyStrings t, BuildContext context) {
    // The profile card at the top of this page is read from the account, so the
    // page is a shape until that read answers.
    if (accountPending(store)) {
      return SingleChildScrollView(
        child: AccountPending(
          store: store,
          p: p,
          t: t,
          kind: SkeletonKind.settings,
        ),
      );
    }
    final bool ar = t.ar;
    // The page was one merged node: a screen reader read the whole of Settings
    // as a single long line with nothing to move through and nothing to press.
    // Its own container with explicit children makes every control a node of
    // its own.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          MediaQuery.of(context).padding.top + 10,
          Space.page,
          28 + bottomInset(context),
        ),
        children: staggerList(<Widget>[
          Row(
            children: <Widget>[
              Semantics(
                button: true,
                label: t.backLabel,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.surface2,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.ring),
                    ),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 18,
                      color: p.ink2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                t.optionsTitle,
                style: MoneyText.base(
                  p,
                  size: 16,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Who this is, at the top and centred: the block he taps to reach the
          // account's own page. Change password lives there now, with the rest
          // of the account, rather than twice on two screens.
          ProfileHeaderBlock(
            store: widget.store,
            compact: true,
            onTap: () => showProfilePage(context, store: widget.store),
          ),
          const SizedBox(height: 26),
          Text(t.appearanceLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(child: _themeTile(p, t, light: true)),
              const SizedBox(width: 12),
              Expanded(child: _themeTile(p, t, light: false)),
            ],
          ),
          const SizedBox(height: 14),
          Text(t.accentLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          _accentRow(p),
          // The gap belongs to the block that follows, not to the section: left
          // here it doubled with the section gap below whenever that block was
          // absent, which is what made the band before LANGUAGE twice the band
          // before APPEARANCE.
          Text(t.languageLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.panel),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              children: <Widget>[
                _langRow(
                  p,
                  t,
                  'English',
                  store.uiLang != 'ar',
                  () => store.setLang('en'),
                ),
                Divider(color: p.ring, height: 1),
                _langRow(
                  p,
                  t,
                  'العربية',
                  store.uiLang == 'ar',
                  () => store.setLang('ar'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(t.countryCurrencyLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: PickerField(
                  palette: p,
                  value: countryName(store.data.settings.country, ar),
                  icon: Icons.public_rounded,
                  onTap: () async {
                    final List<String> codes = kCountryCurrency.keys.toList();
                    final int? picked = await showPickerList(
                      context,
                      title: t.countryLabel,
                      options: <String>[
                        for (final String c in codes) countryName(c, ar),
                      ],
                      selected: codes
                          .indexOf(store.data.settings.country)
                          .clamp(0, codes.length - 1),
                      p: p,
                      t: t,
                      ar: ar,
                      store: store,
                    );
                    if (picked == null) return;
                    // The country picks the default currency for new accounts and
                    // entries. Nothing already recorded moves.
                    await store.setCountry(
                      codes[picked],
                      currency:
                          kCountryCurrency[codes[picked]] ??
                          store.data.settings.currency,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PickerField(
                  palette: p,
                  value: currencyLabel(store.data.settings.currency, ar),
                  icon: Icons.payments_rounded,
                  onTap: () async {
                    final int? picked = await showPickerList(
                      context,
                      title: t.currencyLabel,
                      options: kCurrencies,
                      selected: kCurrencies
                          .indexOf(store.data.settings.currency)
                          .clamp(0, kCurrencies.length - 1),
                      p: p,
                      t: t,
                      ar: ar,
                      store: store,
                    );
                    if (picked != null)
                      await store.setCurrency(kCurrencies[picked]);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(t.monthStartLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          PickerField(
            palette: p,
            value: t.dayOfMonth(store.data.settings.monthStart),
            icon: Icons.event_repeat_rounded,
            onTap: () async {
              final int? picked = await showPickerList(
                context,
                title: t.monthStartLabel,
                options: <String>[
                  for (int i = 1; i <= 28; i++) t.dayOfMonth(i),
                ],
                selected: (store.data.settings.monthStart - 1).clamp(0, 27),
                p: p,
                t: t,
                ar: ar,
                store: store,
              );
              if (picked != null) await store.setMonthStart(picked + 1);
            },
          ),
          if (store.data.settings.monthStart != 1) ...<Widget>[
            const SizedBox(height: 8),
            // The same range the header shows, from the same function, so the
            // setting and the screen it drives read as one thing.
            Text(
              periodLabel(
                store.data.month,
                store.data.settings.monthStart,
                ar: ar,
              ),
              style: MoneyText.base(
                p,
                size: 13,
                w: FontWeight.w700,
                color: p.accentText,
                height: 1.3,
                tracking: 0,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            t.monthStartBody,
            style: MoneyText.base(
              p,
              size: 11.5,
              color: p.ink3,
              height: 1.45,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 22),
          // The lock sits with the other things about this phone, not above his
          // money and appearance settings.
          // The lock is the device's biometrics. A browser tab has none, so
          // the web build does not offer one rather than offering a dead one.
          if (!kIsWeb && store.signedIn) ...<Widget>[
            Text(t.lockLabel.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 10),
            _lockPanel(p, t),
            const SizedBox(height: 22),
          ],
          const SizedBox(height: 22),
          // The assistant: a question about his own money, or a sentence that
          // records an entry. It is one tap from Settings because that is where
          // the rest of the app's tools live, and it opens a page of its own.
          GestureDetector(
            onTap: () => showAssistant(context, store),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.accentWash,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.auto_awesome_outlined,
                      size: 18,
                      color: p.accentText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          ar ? 'المساعد' : 'Assistant',
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w700,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          ar
                              ? 'اسأل عن فلوسك، أو قول سجّل مصروف'
                              : 'Ask about your money, or tell it to record an entry',
                          style: MoneyText.base(
                            p,
                            size: 11,
                            color: p.ink3,
                            height: 1.35,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 18, color: p.ink3),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Where he asked for it: his categories, in Settings, as the first
          // thing on the page rather than behind another menu.
          GestureDetector(
            onTap: () => showCategoryTree(context, store),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.accentWash,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.category_outlined,
                      size: 18,
                      color: p.accentText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          t.categoriesTitle,
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w700,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          t.categoriesSub,
                          style: MoneyText.base(
                            p,
                            size: 11,
                            color: p.ink3,
                            height: 1.35,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    ar
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: 18,
                    color: p.ink3,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          // What a dismissed banner leaves behind: the same count, the same two
          // actions, so nothing sits on the phone without a way to move it.
          const SizedBox(height: 22),
          // Reports first, and plainly: they leave the app and change nothing,
          // so they sit as rows on the page rather than in a card.
          Text(t.reportsLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 6),
          Text(
            t.reportsNote,
            style: MoneyText.base(
              p,
              size: 11.5,
              color: p.ink3,
              height: 1.4,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 8),
          _reportRow(
            p,
            t.reportExcel,
            t.reportExcelBody,
            Icons.table_chart_outlined,
            _exportExcel,
          ),
          _reportRow(
            p,
            t.reportPdf,
            t.reportPdfBody,
            Icons.picture_as_pdf_outlined,
            _exportPdf,
          ),
          const SizedBox(height: 22),
          Text(t.dataLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.panel),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        t.savedSpaceLabel,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          color: p.ink2,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    Text(
                      _size(store.data),
                      textDirection: TextDirection.ltr,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        w: FontWeight.w700,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // What a backup holds, in one line: the promise the file makes.
                Text(
                  t.backupHolds,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: p.ink3,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(child: _action(p, t.backupExport, _exportBackup)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _action(
                        p,
                        t.backupRestore,
                        () => _restoreFromFile(p, t),
                        solid: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  t.storageNote,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: p.ink3,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                if (store.saveFailed) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: p.neg.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.neg.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          t.notSavedTitle,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w700,
                            color: p.neg,
                            height: 1.3,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          t.notSavedBody,
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            color: p.ink2,
                            height: 1.4,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          // The account's own refusal, said out loud. Until now it was kept in
          // the store and shown nowhere: the change looked saved and was gone on
          // the next launch, which is the report he made about the language and
          // the accent reverting.
          if (store.profileError.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: p.neg.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.neg.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.profileRefusedTitle,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w700,
                      color: p.neg,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    t.profileRefusedBody,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink2,
                      height: 1.4,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    store.profileError,
                    textDirection: TextDirection.ltr,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      w: FontWeight.w600,
                      color: p.ink2,
                      height: 1.4,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
          ],
          // A debug build shows where the cold start went, on this phone and
          // without a cable: five seconds is not one number, it is a list of
          // steps, and the slow one has to be named before it can be fixed.
          if (startupMarks.isNotEmpty) ...<Widget>[
            const SizedBox(height: 22),
            Text('STARTUP', style: MoneyText.label(p)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(Radii.panel),
                border: Border.all(color: p.ring),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Total to the last step',
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            color: p.ink2,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      Text(
                        '${startupTotal}ms',
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ],
                  ),
                  for (final MapEntry<String, int> step in startupSteps)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              step.key,
                              style: MoneyText.base(
                                p,
                                size: 11.5,
                                color: p.ink3,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ),
                          Text(
                            '${step.value}ms',
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              w: FontWeight.w600,
                              color: p.ink2,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          Text(t.aboutLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.panel),
              border: Border.all(color: p.ring),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    t.versionLabel,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      color: p.ink2,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
                Text(
                  // The number a person reads. The build number after the '+'
                  // is Android's version code: it orders updates on a phone and
                  // says nothing on a settings screen.
                  appVersionLabel,
                  textDirection: TextDirection.ltr,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    w: FontWeight.w700,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // Sign out alone at the end: its own card, its own space above it,
          // and the only red thing on the page.
          Semantics(
            container: true,
            button: true,
            label: t.signOut,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: _signOut,
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(Radii.panel),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  t.signOut,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w700,
                    color: p.neg,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
        ]),
      ),
    );
  }

  /// The app lock: what it does, whether it is on, and the two things he can
  /// change about it. Turning it off asks for the passcode, so the lock cannot
  /// be removed by whoever is holding the phone.
  Widget _lockPanel(Palette p, MoneyStrings t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            appLock.on ? t.lockLabel : t.lockLabel,
            style: MoneyText.base(
              p,
              size: 13.5,
              w: FontWeight.w700,
              height: 1.25,
              tracking: -0.01,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            appLock.on ? t.lockOnBody : t.lockOffBody,
            style: MoneyText.base(
              p,
              size: 11.5,
              color: p.ink3,
              height: 1.45,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            container: true,
            button: true,
            label: appLock.on ? t.lockChange : t.lockTurnOn,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () async {
                if (!appLock.on) {
                  await showLockSetup(context, palette: p, strings: t);
                } else {
                  await showLockSetup(
                    context,
                    palette: p,
                    strings: t,
                    changing: true,
                  );
                }
                if (mounted) setState(() {});
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  appLock.on ? t.lockChange : t.lockTurnOn,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w700,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ),
          if (appLock.on) ...<Widget>[
            const SizedBox(height: 10),
            Semantics(
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      t.lockBioRow,
                      style: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                  if (appLock.bioAvailable)
                    Switch(
                      value: appLock.bio,
                      activeThumbColor: kAccent,
                    onChanged: (bool v) async {
                      await appLock.setBio(v);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () async {
                await appLock.disable();
                if (mounted) setState(() {});
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.ring),
                ),
                child: Text(
                  t.lockTurnOff,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w600,
                    color: p.neg,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Where the account lives. There is no session yet, so the panel says that
  /// instead of showing an email and a verified tick it does not have.
  /// His name and phone, typed by him. Nothing is prefilled and nothing is
  /// invented: an empty field stays empty.
  Future<void> _signOut() async {
    final Palette p = store.lightTheme ? Palette.light : Palette.dark;
    final MoneyStrings t = MoneyStrings(store.uiLang);
    final bool ok = await _confirm(
      p,
      t,
      title: t.signOut,
      body: t.signOutBody,
      confirm: t.signOut,
    );
    if (!ok) return;
    final String? refused = await store.signOut();
    if (!mounted) return;
    if (refused != null) {
      // Nothing was signed out: the work he did is still waiting to be sent.
      store.showToast(refused);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirm(
    Palette p,
    MoneyStrings t, {
    required String title,
    required String body,
    required String confirm,
    bool danger = false,
  }) async {
    final bool? yes = await showModalBottomSheet<bool>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            18,
            Space.page,
            18 + bottomInset(ctx),
          ),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: MoneyText.base(
                  p,
                  size: 16,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => Navigator.of(ctx).pop(true),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: danger ? p.neg : kAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    confirm,
                    style: MoneyText.base(
                      p,
                      size: 13.5,
                      w: FontWeight.w700,
                      color: Colors.white,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => Navigator.of(ctx).pop(false),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.ring),
                  ),
                  child: Text(
                    t.cancel,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w600,
                      color: p.ink2,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return yes ?? false;
  }

  Widget _accentRow(Palette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          for (final Accent a in kAccents)
            Semantics(
              label: store.uiLang == 'ar' ? a.ar : a.en,
              button: true,
              selected: store.accent == a.id,
              child: GestureDetector(
                onTap: () => store.setAccent(a.id),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: store.accent == a.id ? p.ink : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: <Color>[a.fill, a.soft]),
                    ),
                    child: store.accent == a.id
                        ? const Center(
                            child: Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A small picture of the app in each mode, so the choice is made by looking
  /// rather than by reading the word light or dark.
  Widget _themeTile(Palette p, MoneyStrings t, {required bool light}) {
    final Palette preview = light ? Palette.light : Palette.dark;
    final bool on = store.lightTheme == light;
    return GestureDetector(
      onTap: () => store.setTheme(light ? 'light' : 'dark'),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: on ? kAccent.withValues(alpha: 0.10) : p.surface,
          borderRadius: BorderRadius.circular(Radii.panel),
          border: Border.all(color: on ? kAccent : p.ring, width: on ? 1.6 : 1),
        ),
        child: Column(
          children: <Widget>[
            Container(
              height: 76,
              decoration: BoxDecoration(
                color: preview.canvas,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      height: 7,
                      width: 34,
                      decoration: BoxDecoration(
                        color: preview.ink3,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 30,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[kAccent, kAccentSecond],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: <Widget>[
                        for (int i = 0; i < 4; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Container(
                                height: 5,
                                decoration: BoxDecoration(
                                  color: preview.ink3.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (on) ...<Widget>[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: p.accentText,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  light ? t.lightLabel : t.darkLabel,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w700,
                    color: on ? p.accentText : p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _langRow(
    Palette p,
    MoneyStrings t,
    String label,
    bool on,
    VoidCallback onTap,
  ) {
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: on ? FontWeight.w700 : FontWeight.w600,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
              if (on) Icon(Icons.check_rounded, size: 18, color: p.accentText),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(
    Palette p,
    String label,
    VoidCallback onTap, {
    bool solid = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: solid ? kAccent : p.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: solid ? kAccent : p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(
            p,
            size: 12.5,
            w: FontWeight.w700,
            color: solid ? Colors.white : p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
  }

  /// A report row: a name, one line of what it is, and the mark. Plain, because
  /// nothing here changes anything.
  Widget _reportRow(
    Palette p,
    String title,
    String body,
    IconData icon,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: p.ink2),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: MoneyText.base(
                      p,
                      size: 13.5,
                      w: FontWeight.w600,
                      height: 1.25,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink3,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              MoneyScope.of(context).rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              size: 18,
              color: p.ink3,
            ),
          ],
        ),
      ),
    );
  }

  /// The workbook for the period on screen, built from the app's own figures
  /// and written as a real .xlsx.
  Future<void> _exportExcel() async {
    final String month = store.data.month;
    final String filename = 'moneyday-report-$month.xlsx';
    final List<int> bytes = reportWorkbook(
      store.data,
      ar: store.uiLang == 'ar',
    );
    final String path = await saveBytes(filename, bytes);
    if (!mounted) return;
    await _savedDialog(filename: filename, path: path);
  }

  /// The PDF for the period on screen, from the same figures.
  Future<void> _exportPdf() async {
    final String month = store.data.month;
    final String filename = 'moneyday-report-$month.pdf';
    final List<int> bytes = await reportPdf(
      store.data,
      ar: store.uiLang == 'ar',
    );
    final String path = await saveBytes(filename, bytes);
    if (!mounted) return;
    await _savedDialog(filename: filename, path: path);
  }

  String _size(MoneyData d) {
    final int n = backupJson(d).length;
    // The size is a figure he reads, so it follows the interface's digits.
    return localizeDigits(
      n < 1024 ? '$n B' : '${(n / 1024).toStringAsFixed(1)} KB',
    );
  }
}
