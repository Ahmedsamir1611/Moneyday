import 'dart:async';

import '../data/reminders.dart';
import 'auto_added_sheet.dart';
import '../design/motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/csv_export.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/applock.dart';
import '../data/backup.dart';
import '../data/csv.dart';
import '../data/file_pick.dart';
import '../data/store.dart';
import '../data/version.dart';
import '../design/components.dart';
import 'automation_page.dart';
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
        child: _SettingsPage(store: store),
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

/// The automation glyph that sits beside the gear on Home: the page that
/// records entries from bank messages has its own door.
class AutomationButton extends StatelessWidget {
  const AutomationButton({super.key, required this.store});
  final MoneyStore store;

  @override
  Widget build(BuildContext context) {
    return PillButton(
      icon: Icons.bolt_rounded,
      semanticLabel: MoneyStrings(store.uiLang).autoTitle,
      onTap: () => showAutomationPage(context, store: store),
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
        final Palette p = store.lightTheme ? Palette.light : Palette.dark;
        _editIdentity(p, MoneyStrings(store.uiLang), store.data.settings);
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

  bool _copied = false;

  /// What the download button says after a save, or null for its normal label.
  String? _shareState;
  bool _copyFailed = false;
  Timer? _timer;

  MoneyStore get store => widget.store;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// The backups on this phone, newest first, as a sheet. Tapping one reads it
  /// back through the same payload reader every other load uses.
  Future<void> _restore(Palette p, MoneyStrings t) async {
    final List<String> files = await listBackups();
    if (!mounted) return;
    final String? picked = await showModalBottomSheet<String>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            18,
            Space.page,
            20 + bottomInset(ctx),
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
                t.restoreTitle,
                style: MoneyText.base(
                  p,
                  size: 18,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                t.restoreNote,
                style: MoneyText.base(
                  p,
                  size: 12,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 14),
              if (files.isEmpty)
                Text(
                  t.restoreNone,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink2,
                    height: 1.3,
                    tracking: 0,
                  ),
                )
              else
                for (final String f in files)
                  GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(f),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: p.surface2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.ring),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.history_rounded, size: 17, color: p.ink2),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              f.split('/').last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: MoneyText.base(
                                p,
                                size: 12,
                                w: FontWeight.w600,
                                color: p.ink,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    final String text = await readBackup(picked);
    final String? bad = text.isEmpty
        ? 'unreadable'
        : await store.restoreBackupPayload(text);
    if (!mounted) return;
    store.showToast(bad == null ? t.restoreDone : bad);
  }

  /// Reading a CSV he brings from the web app: it says what it found and what
  /// is already here, and writes nothing until he adds.
  Future<void> _importCsv(Palette p, MoneyStrings t) async {
    final TextEditingController paste = TextEditingController();
    CsvScan? scan;
    String note = '';
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: StatefulBuilder(
          builder:
              (
                BuildContext ctx,
                void Function(void Function()) setSheet,
              ) => Container(
                padding: EdgeInsets.fromLTRB(
                  Space.page,
                  16,
                  Space.page,
                  18 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                decoration: BoxDecoration(
                  color: p.sheet,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(Radii.panel),
                  ),
                  border: Border.all(color: p.ring),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      t.csvImportTitle,
                      style: MoneyText.base(
                        p,
                        size: 15,
                        w: FontWeight.w700,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.csvImportHint,
                      style: MoneyText.base(
                        p,
                        size: 11.5,
                        color: p.ink3,
                        height: 1.4,
                        tracking: 0,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (canPickCsv)
                      _action(p, t.csvPickFile, () async {
                        final PickedCsv got = await pickCsv();
                        if (!ctx.mounted) return;
                        if (got.cancelled) return;
                        if (!got.ok) {
                          setSheet(() => note = t.csvPickFailed(got.error));
                          return;
                        }
                        final CsvScan read = scanCsv(got.text, store.data);
                        setSheet(() {
                          scan = read;
                          note =
                              '${got.name} · ${read.fatal.isNotEmpty ? read.fatal : t.csvImportFound(read.ok, read.dup, read.errors)}';
                        });
                      }, solid: true),
                    if (canPickCsv) const SizedBox(height: 8),
                    Text(
                      t.csvOrPaste,
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        color: p.ink3,
                        height: 1.3,
                        tracking: 0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 96,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: p.surface2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.ring),
                      ),
                      child: TextField(
                        controller: paste,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w500,
                          color: p.ink,
                          height: 1.3,
                          tracking: 0,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'date,type,category,account,...',
                          hintStyle: MoneyText.base(
                            p,
                            size: 11,
                            color: p.ink3,
                            height: 1.3,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                    if (scan != null && scan!.rows.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        t.csvImportFound(scan!.ok, scan!.dup, scan!.errors),
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w600,
                          color: p.ink2,
                          height: 1.3,
                          tracking: 0,
                        ),
                      ),
                    ],
                    if (note.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        note,
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w500,
                          color: p.ink3,
                          height: 1.3,
                          tracking: 0,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _action(p, t.csvImportRead, () {
                            final CsvScan got = scanCsv(paste.text, store.data);
                            setSheet(() {
                              scan = got;
                              note = got.fatal.isNotEmpty ? got.fatal : '';
                            });
                          }),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _action(
                            p,
                            t.csvImportAdd(scan?.ok ?? 0),
                            () async {
                              final CsvScan? got = scan;
                              if (got == null || got.ok == 0) {
                                setSheet(() => note = t.csvImportNothing);
                                return;
                              }
                              final int wrote = await store.commitCsv(got);
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              store.showToast(t.csvImportDone(wrote));
                            },
                            solid: true,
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

  Future<void> _copy() async {
    final String csv = buildCsv(store.data);
    bool ok = true;
    try {
      await Clipboard.setData(ClipboardData(text: csv));
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _copied = ok;
      _copyFailed = !ok;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted)
        setState(() {
          _copied = false;
          _copyFailed = false;
        });
    });
  }

  /// Saves the file first, then says what happened. The dialog claims saved
  /// only when the file is on the device, and a cancelled share does not
  /// change what the dialog says, because the file is still there.
  Future<void> _download() async {
    final String csv = buildCsv(store.data);
    final String filename = csvFilename(store.data, DateTime.now());
    final String path = await saveCsv(filename, csv);
    if (!mounted) return;
    setState(() => _shareState = null);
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
                            ? (kCsvCanOpen ? t.csvSavedTitle : t.csvHandedTitle)
                            : t.csvCouldNotSave,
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
                    t.csvFailedBody,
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
                    if (ok && kCsvCanOpen) ...<Widget>[
                      Expanded(
                        child: _dialogButton(p, t.shareLabel, () async {
                          final String outcome = await shareCsv(path);
                          if (!mounted) return;
                          Navigator.of(ctx).pop();
                          if (outcome != 'shared') {
                            store.showToast(
                              outcome == 'dismissed'
                                  ? t.csvNotShared
                                  : t.csvUnavailable,
                            );
                          }
                        }, solid: true),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _dialogButton(p, t.openFileLabel, () async {
                          await openCsv(path);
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
        final Palette palette = store.lightTheme
            ? Palette.light
            : Palette.dark;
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

  Widget _body(Palette p, MoneyStrings t, BuildContext context) {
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
          // The account belongs at the foot of the screen: it is where he ends
          // up, not the first thing he is told about this phone.
          const SizedBox(height: 22),
          Text(t.accountLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          _accountCard(p, t),
          if (store.signedIn) ...<Widget>[
            const SizedBox(height: 10),
            _passwordRow(p, t),
          ],
          const SizedBox(height: 22),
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
          if (store.autoWrittenEntries.isNotEmpty) ...<Widget>[
            const SizedBox(height: 22),
            Text(
              t.autoAddedTitle(store.autoWrittenEntries.length).toUpperCase(),
              style: MoneyText.label(p),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => showAutoAddedSheet(context, store),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(Radii.control),
                  border: Border.all(color: p.ring),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        t.autoAddedBody,
                        style: MoneyText.base(
                          p,
                          size: 12,
                          color: p.ink2,
                          height: 1.35,
                          tracking: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(Icons.chevron_right_rounded, size: 18, color: p.ink3),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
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
          if (store.signedIn) ...<Widget>[
            Text(t.lockLabel.toUpperCase(), style: MoneyText.label(p)),
            const SizedBox(height: 10),
            _lockPanel(p, t),
            const SizedBox(height: 22),
          ],
          const SizedBox(height: 22),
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
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _action(
                        p,
                        _copied
                            ? t.copiedToast
                            : (_copyFailed ? t.copyFailed : t.copyCsv),
                        _copy,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _action(
                        p,
                        _shareState ?? t.downloadCsv,
                        _download,
                        solid: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // The way in: the file the web app wrote, read before anything is
                // written, with what is already here marked.
                _action(p, t.csvImportTitle, () => _importCsv(p, t)),
                const SizedBox(height: 10),
                // The rescue copies the app writes before it clears anything are
                // only worth having if he can put one back.
                _action(p, t.restoreLabel, () => _restore(p, t)),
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
                  kAppVersion,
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
          const SizedBox(height: 28),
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
  Future<void> _editIdentity(Palette p, MoneyStrings t, Settings s) async {
    final TextEditingController name = TextEditingController(text: s.name);
    final TextEditingController phone = TextEditingController(text: s.phone);
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Directionality(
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
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.profileEditTitle,
                  style: MoneyText.base(
                    p,
                    size: 15,
                    w: FontWeight.w700,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        store.accountEmail.isEmpty
                            ? t.accountNone
                            : store.accountEmail,
                        textDirection: TextDirection.ltr,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          color: p.ink2,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    if (store.accountVerified) ...<Widget>[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: p.accentText,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                _field(p, t, name, t.profileNameLabel),
                const SizedBox(height: 10),
                _field(p, t, phone, t.profilePhoneLabel, numeric: true),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () async {
                    await widget.store.setProfile(
                      name: name.text.trim(),
                      phone: phone.text.trim(),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      t.save,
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
              ],
            ),
          ),
        ),
      ),
    );
    name.dispose();
    phone.dispose();
  }

  Widget _field(
    Palette p,
    MoneyStrings t,
    TextEditingController c,
    String label, {
    bool numeric = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.ring),
          ),
          child: Center(
            child: TextField(
              controller: c,
              keyboardType: numeric ? TextInputType.phone : TextInputType.text,
              textDirection: numeric ? TextDirection.ltr : null,
              style: MoneyText.base(
                p,
                size: 14,
                w: FontWeight.w600,
                height: 1.2,
                tracking: 0,
              ),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
              ),
            ),
          ),
        ),
      ],
    );
  }


  Widget _accountCard(Palette p, MoneyStrings t) {
    final Settings s = store.data.settings;
    final String name = (reviewProfileName.isNotEmpty
            ? reviewProfileName
            : s.name)
        .trim();
    final String initials = name.isEmpty
        ? '?'
        : name
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String w) => w.characters.first)
              .join();
    final String address = store.signedIn || store.accountNeedsReauth
        ? store.accountEmail
        : t.accountNone;
    return Semantics(
      container: true,
      button: true,
      label: '${name.isEmpty ? t.profileAddName : name}, $address',
      child: GestureDetector(
        onTap: () => _editIdentity(p, t, s),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.accentWash,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.accentLine),
                ),
                child: Text(
                  initials,
                  style: MoneyText.base(
                    p,
                    size: 16,
                    w: FontWeight.w700,
                    color: p.accentText,
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            name.isEmpty ? t.profileAddName : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MoneyText.base(
                              p,
                              size: 14.5,
                              w: FontWeight.w700,
                              color: name.isEmpty ? p.ink2 : p.ink,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                        if (store.accountVerified) ...<Widget>[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified_rounded,
                            size: 15,
                            color: p.accentText,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: MoneyText.base(
                        p,
                        size: 11.5,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                t.ar
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 18,
                color: p.ink3,
              ),
            ],
          ),
        ),
      ),
    );
  }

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
    await store.signOut();
    if (mounted) Navigator.of(context).pop();
  }

  /// The app has no way to set a password inside a session, so this sends the
  /// reset link the account already knows how to send, and says so.
  Future<void> _changePassword() async {
    final String? bad = await store.requestPasswordReset();
    if (!mounted) return;
    final MoneyStrings t = MoneyStrings(store.uiLang);
    store.showToast(bad ?? t.resetSent);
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
  Widget _passwordRow(Palette p, MoneyStrings t) {
    return Semantics(
      container: true,
      button: true,
      label: t.changePassword,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _changePassword,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.changePassword,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
              Icon(
                t.ar
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 18,
                color: p.ink3,
              ),
            ],
          ),
        ),
      ),
    );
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

  String _size(MoneyData d) {
    final int n = buildCsv(d).length;
    return n < 1024 ? '$n B' : '${(n / 1024).toStringAsFixed(1)} KB';
  }
}
