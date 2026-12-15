import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/models.dart';
import 'data/reminders.dart';
import 'data/store.dart';
import 'design/theme.dart';
import 'design/tokens.dart';
import 'i18n/strings.dart';
import 'review.dart';
import 'shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Demo entry points so the build can be reviewed in both modes and both
  // languages: ?theme=light&lang=ar&screen=activity
  final Map<String, String> q = Uri.base.queryParameters;
  // The saved mode, language and accent are read before the first frame, so
  // the app never paints in one colour and then swaps to the one he chose.
  String savedTheme = 'dark';
  String savedLang = 'en';
  String savedAccent = 'indigo';
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(MoneyStore.kSettings);
    if (raw != null) {
      final dynamic m = jsonDecode(raw);
      if (m is Map<String, dynamic>) {
        if (m['theme'] is String) savedTheme = m['theme'] as String;
        if (m['lang'] is String) savedLang = m['lang'] as String;
        if (m['accent'] is String) savedAccent = m['accent'] as String;
      }
    }
  } catch (_) {
    // A damaged settings blob is not worth a crash: the defaults above stand.
  }
  applyAccent(accentById(savedAccent));
  reviewSheet = q['sheet'] ?? '';
  reviewAddBillDay = int.tryParse(q['addbill'] ?? '') ?? 0;
  reviewBudgetEdit = q['budgetedit'] == '1';
  reviewAccountSheet = q['accountsheet'] == '1';
  reviewEntrySheet = q['entrysheet'] ?? '';
  reviewCats = int.tryParse(q['cats'] ?? '') ?? 0;
  reviewSignIn = q['signin'] == '1';
  reviewSettings = q['settings'] == '1';
  reviewAccent = q['accent'] ?? '';
  reviewAutomation = q['automation'] == '1';
  reviewQueue = q['queue'] == '1';
  reviewAddEntry = q['addentry'] ?? '';
  reviewGoalSheet = q['goalsheet'] ?? '';
  reviewAddGoal = q['addgoal'] == '1';
  reviewQuick = q['quick'] ?? '';
  runApp(MoneydayApp(
    palette: (q['theme'] ?? savedTheme) == 'light' ? Palette.light : Palette.dark,
    accentId: savedAccent,
    lang: (q['lang'] ?? savedLang) == 'ar' ? 'ar' : 'en',
    initialTab: q['screen'] == 'activity'
        ? 1
        : (q['screen'] == 'analysis'
            ? 2
            : (q['screen'] == 'bills'
                ? 3
                : (q['screen'] == 'budgets' ? 4 : (q['screen'] == 'accounts' ? 5 : 0)))),
  ));
}

class MoneydayApp extends StatefulWidget {
  const MoneydayApp({super.key, required this.palette, required this.accentId, required this.lang, this.initialTab = 0});
  final Palette palette;
  final String accentId;
  final String lang;
  final int initialTab;

  @override
  State<MoneydayApp> createState() => _MoneydayAppState();
}

class _MoneydayAppState extends State<MoneydayApp> with SingleTickerProviderStateMixin {
  final MoneyStore _store = MoneyStore();

  /// A soft dip whenever the accent changes. The whole app repaints at once on
  /// a new accent, and a hard cut reads as a flicker; this fades down and back
  /// over 280ms, so the colour arrives rather than snapping.
  late final AnimationController _accentFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  String _lastAccent = '';

  void _watchAccent() {
    if (_store.accent == _lastAccent) return;
    _lastAccent = _store.accent;
    _accentFade.forward(from: 0);
  }

  @override
  void dispose() {
    _store.removeListener(_watchAccent);
    _accentFade.dispose();
    super.dispose();
  }
  /// Review hook: ?inset=34 pretends the phone reports a gesture band, so the
  /// dock, the Add button and the scroll padding can be seen clear of it.
  double _inset = 0;

  @override
  void initState() {
    super.initState();
    _inset = double.tryParse(Uri.base.queryParameters['inset'] ?? '') ?? 0;
    _store.uiLang = widget.lang;
    _store.lightTheme = widget.palette.bright;
    _store.accent = widget.accentId;
    _lastAccent = _store.accent;
    _store.addListener(_watchAccent);
    // A saved choice is what he sees, unless this URL asked for a mode.
    final Map<String, String> q = Uri.base.queryParameters;
    final bool askedLang = q.containsKey('lang');
    final bool askedTheme = q.containsKey('theme');
    Reminders.init();
    _store.load().then((_) {
          if (!askedLang) _store.uiLang = _store.data.settings.lang;
          if (!askedTheme) _store.lightTheme = _store.data.settings.theme == 'light';
      if (reviewAddGoal) {
        _store.saveGoal(Goal(
          id: _store.nextGoalId(),
          name: 'Trip to Alexandria',
          saved: 3000,
          target: 9000,
        ));
      }
      if (reviewAddEntry.isNotEmpty) {
        // The same store call the sheet's Save makes.
        final DateTime n = DateTime.now();
        final String day = '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
        _store.upsertEntry(Entry(
          id: _store.nextEntryId(),
          date: day,
          amount: 480,
          type: reviewAddEntry,
          categoryId: reviewAddEntry == 'out' ? 'c1' : (reviewAddEntry == 'in' ? 'c6' : ''),
          accountId: _store.data.accounts.isEmpty ? '' : _store.data.accounts.first.id,
          toAccountId: reviewAddEntry == 'xfer' && _store.data.accounts.length > 1 ? _store.data.accounts[1].id : '',
          merchant: reviewAddEntry == 'xfer' ? '' : 'Groceries run',
          month: day.substring(0, 7),
          time: '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
        ));
      }
      if (reviewAddBillDay <= 0) return;
      // Same store call the sheet's Save button makes, so a capture proves the
      // day order and the hero total rather than a separate drawing path.
      _store.upsertBill(Bill(
        id: _store.nextBillId(),
        name: 'Electricity',
        amount: 320,
        sub: false,
        day: reviewAddBillDay,
        paidMonths: const <String>[],
        skippedMonth: '',
        paused: false,
        accountId: _store.data.accounts.isEmpty ? '' : _store.data.accounts.first.id,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    // The whole app listens to the store, so a theme or language change
    // repaints every route, including the page behind an open sheet.
    return AnimatedBuilder(
      animation: _store,
      builder: (BuildContext context, Widget? _) => MaterialApp(
      title: 'Moneyday',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: kFont,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(seedColor: kAccent, brightness: _store.lightTheme ? Brightness.light : Brightness.dark),
      ),
      home: AnimatedBuilder(
        animation: _store,
        builder: (BuildContext context, Widget? _) {
          Widget shell = Shell(
            store: _store,
            palette: _store.lightTheme ? Palette.light : Palette.dark,
            strings: MoneyStrings(_store.uiLang),
            initialTab: widget.initialTab,
          );
          shell = AnimatedBuilder(
            animation: _accentFade,
            builder: (BuildContext context, Widget? kid) {
              final double v = Curves.easeInOut.transform(_accentFade.value);
              return Opacity(opacity: 0.72 + 0.28 * v, child: kid);
            },
            child: shell,
          );
          if (_inset > 0) {
            final MediaQueryData m = MediaQuery.of(context);
            shell = MediaQuery(
              data: m.copyWith(
                padding: m.padding.copyWith(bottom: _inset),
                viewPadding: m.viewPadding.copyWith(bottom: _inset),
              ),
              child: shell,
            );
          }
          return shell;
        },
      ),
      ),
    );
  }
}
