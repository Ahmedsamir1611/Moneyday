import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'i18n/latin_digits.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'data/applock.dart';
import 'data/models.dart';
import 'data/reminders.dart';
import 'data/secure.dart';
import 'data/startup_trace.dart';
import 'data/store.dart';
import 'data/version.dart';
import 'data/sync_engine.dart';
import 'data/supabase.dart';
import 'design/privacy.dart';
import 'design/theme.dart';
import 'design/tokens.dart';
import 'i18n/strings.dart';
import 'review.dart';
import 'screens/lock_page.dart';
import 'screens/onboarding_page.dart';
import 'screens/reminder_ask.dart';
import 'screens/signin_page.dart';
import 'screens/update_gate.dart';
import 'screens/verify_page.dart';
import 'shell.dart';
import 'web/web_shell.dart';

Future<void> main() async {
  // One clock, started on the first line: every row below is measured from
  // here, and the phone's own rows - the process, the activity, the engine -
  // are read once and put in front of them.
  startupStart();
  WidgetsFlutterBinding.ensureInitialized();
  // The ledger on the phone is sealed from here on: every row this build reads
  // or writes goes through the phone's own key. Switched on before the store
  // opens, so the first read is already through the lock.
  Secure.enable();
  // The version the app reports comes from the installed package, not from a
  // constant compiled beside it: a build whose manifest and constant disagreed
  // offered an update it had already installed, on every launch.
  await loadPlatformVersion();
  startupMark('engine ready');
  // The phone's own half of the start, and the values it read for us while the
  // engine was coming up: with these, a signed-in launch never waits on the
  // preferences file before the first frame.
  final Map<String, Object?>? phone = await startupReadPhoneMarks();
  // Every error the framework catches is printed with its Dart stack, so a
  // release build in a browser can still say what went wrong instead of only
  // that something did.
  // Errors that escape the framework - a failed future nobody awaited - are
  // the ones that would otherwise reach the browser as a bare Error.
  PlatformDispatcher.instance.onError = (Object e, StackTrace s) {
    // ignore: avoid_print
    print('ASYNC_ERROR: $e | $s');
    return true;
  };
  FlutterError.onError = (FlutterErrorDetails d) {
    // ignore: avoid_print
    print('FLUTTER_ERROR: ${d.exceptionAsString()} | ${d.stack ?? ''}');
    FlutterError.presentError(d);
  };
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
  reviewEditAccount = q['editaccount'] ?? '';
  reviewHero = q['hero'] ?? '';
  reviewPayRent = q['payrent'] == '1';
  reviewMonthStart = int.tryParse(q['monthstart'] ?? '') ?? 0;
  reviewPending = int.tryParse(q['pending'] ?? '') ?? 0;
  reviewEntrySheet = q['entrysheet'] ?? '';
  reviewCats = int.tryParse(q['cats'] ?? '') ?? 0;
  reviewSignIn = q['signin'] == '1';
  reviewSettings = q['settings'] == '1';
  // Review hooks for the account card: a real name and a verified badge, and
  // the editor itself, so a capture can show the screen he is judging.
  reviewProfileName = q['name'] ?? '';
  reviewVerified = q['verified'] == '1';
  reviewIdentity = q['identity'] == '1';
  reviewAccent = q['accent'] ?? '';
  reviewAutomation = q['automation'] == '1';
  reviewSenders = q['senders'] != null;
  reviewSendersOpen = q['senders'] ?? '';
  reviewQueue = q['queue'] == '1';
  reviewVerifyCode = q['verify'] == 'code';
  reviewOnboard = q['onboard'] == '1';
  reviewNoTour = q['notour'] == '1';
  reviewVerifyOpen = (q['verify'] ?? '').isNotEmpty;
  reviewImport = q['import'] ?? '';
  reviewBalances = q['balances'] == '1';
  reviewPieAnim = q['pieanim'] == '1';
  reviewImportRange = int.tryParse(q['importRange'] ?? '') ?? -1;
  // Review hook: open the Link and add sheet for the first held message, so a
  // capture can show the sheet itself rather than a tap that has to find it.
  reviewLinkHeld = q['linkheld'] == '1';
  reviewIgnoreHeld = q['ignoreheld'] == '1';
  reviewRemindAsk = q['remindask'] == '1';
  reviewAddEntry = q['addentry'] ?? '';
  reviewGoalSheet = q['goalsheet'] ?? '';
  reviewAddGoal = q['addgoal'] == '1';
  reviewQuick = q['quick'] ?? '';
  reviewCatManage = q['catmanage'] ?? '';
  reviewCatEdit = q['catedit'] ?? '';
  reviewCustomBank = q['custombank'] == '1';
  reviewSelectFirst = q['select'] == '1';
  reviewCatWalk = q['catwalk'] ?? '';
  reviewMultiCurrency = q['multicur'] == '1';
  // The ledger on this phone, read before the first frame: the rows that were
  // here at the last launch are on the screen at the first one, and the account
  // is asked afterwards. Reading it after runApp is what put a shape on a page
  // whose numbers were already in the device.
  startupMark('settings read');
  final MoneyStore opened = MoneyStore();
  try {
    await opened.load(phone: phone);
  } catch (_) {
    // A store that cannot read itself still opens: the screens read the account
    // and say so.
  }
  // The account's client, started once. It tolerates having no network: the
  // app opens on the cache either way.
  startupMark('ledger loaded');
  // A signed-in phone keeps no settings blob of its own: the account's row is
  // the only copy, and what is on the screen before it answers is the account's
  // last copy. Taking the mode, the language and the accent from it is what
  // keeps the first frame in the theme he chose instead of flashing the
  // default and swapping a moment later.
  if (!q.containsKey('theme') && opened.data.settings.theme.isNotEmpty) {
    savedTheme = opened.data.settings.theme;
  }
  if (!q.containsKey('lang') && opened.data.settings.lang.isNotEmpty) {
    savedLang = opened.data.settings.lang;
  }
  if (!q.containsKey('accent') && opened.data.settings.accent.isNotEmpty) {
    savedAccent = opened.data.settings.accent;
    applyAccent(accentById(savedAccent));
  }
  // Whether the first frame was drawn from the account's own copy, and what
  // came back on the wire. Two rows, so a launch that opens on a shape says
  // why instead of being guessed at.
  startupMark(
    'cache ${opened.cacheNote.isEmpty ? 'unknown' : opened.cacheNote}',
  );
  // The lock is read here, before the first frame, so a locked app draws the
  // passcode screen first instead of showing the home screen for a moment and
  // then covering it. It is a local read: a few milliseconds.
  try {
    await appLock.load();
    startupMark('lock read');
  } catch (_) {}
  unawaited(startSupabase());
  startupMark('runApp');
  runApp(
    MoneydayApp(
      store: opened,
      palette: (q['theme'] ?? savedTheme) == 'light'
          ? Palette.light
          : Palette.dark,
      accentId: savedAccent,
      lang: (q['lang'] ?? savedLang) == 'ar' ? 'ar' : 'en',
      initialTab: q['screen'] == 'activity'
          ? 1
          : (q['screen'] == 'analysis'
                ? 2
                : (q['screen'] == 'bills'
                      ? 3
                      : (q['screen'] == 'budgets'
                            ? 4
                            : (q['screen'] == 'accounts' ? 5 : 0)))),
    ),
  );
}

class MoneydayApp extends StatefulWidget {
  const MoneydayApp({
    super.key,
    required this.palette,
    required this.accentId,
    required this.lang,
    this.initialTab = 0,
    this.store,
  });
  final Palette palette;
  final String accentId;
  final String lang;
  final int initialTab;

  /// The ledger, read from this phone before the first frame.
  ///
  /// The rows are already here: opening the app on a shape while the phone
  /// holds every row it needs is a second of "loading" for nothing, and he read
  /// it as the app being slow on a fast connection.
  final MoneyStore? store;

  @override
  State<MoneydayApp> createState() => _MoneydayAppState();
}

class _MoneydayAppState extends State<MoneydayApp>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// The client's own stream, kept so it can be cancelled with the state.
  StreamSubscription<AuthState>? _authSub;
  late final MoneyStore _store = widget.store ?? MoneyStore();

  /// Every refused write, written to the log with the row it tried to send. A
  /// refusal the user reports is then a payload and a code to read, not a
  /// sentence to guess at.
  /// Sync lines carry amounts and merchant names, so they exist in a debug
  /// build only. `debugPrint` still writes to logcat in a release build, which
  /// is how a money figure ends up in a log a stranger can read.
  static void _logWrite(String line) {
    if (!kDebugMode) return;
    debugPrint('moneyday $line');
  }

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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The lock follows the app out of the screen: away for longer than the
    // grace period and it asks again, a glance at another app and it does not.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden)
      appLock.onPaused();
    // Coming back to the front is when a row the account refused, or a sync
    // that never finished, gets another go without him closing the app.
    if (state == AppLifecycleState.resumed) {
      // The date can have moved while the app was away. The period on screen is
      // derived from today and the start day, so it is re-derived here rather
      // than left on the cycle it was launched in - unless he moved the month
      // himself, in which case it stays where he put it.
      _store.refreshPeriod();
      unawaited(_store.retryPendingSync());
    }
  }

  /// The first frame that carries the real content rather than a shape.
  ///
  /// The table used to stop at the framework's first frame, which is blind to
  /// the gap he actually sees: the frame paints, and a shimmer sits on it until
  /// the account answers. This marks the frame after rows are on the screen, so
  /// a skeleton that is still there has a number of its own.
  bool _contentMarked = false;

  void _watchContent() {
    if (_contentMarked || !_store.hasLocalData) return;
    _contentMarked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      startupMark('content ready');
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_watchContent);
    _store.removeListener(_watchAccent);
    _accentFade.dispose();
    super.dispose();
  }

  /// Review hook: ?inset=34 pretends the phone reports a gesture band, so the
  /// dock, the Add button and the scroll padding can be seen clear of it.
  double _inset = 0;

  /// Whether he has seen the first-run tour on this install. Read before the
  /// first frame so the app never paints the shell and then covers it.
  bool _onboarded = true;
  static const String _kOnboarded = 'money-tracker.onboarded.v1';

  /// The app's navigator, so a sheet that has to open from above the pages -
  /// the first-launch notification ask - has somewhere to open from. This
  /// state's own context sits above the MaterialApp, where there is no
  /// navigator at all.
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    if (kDebugMode) SyncEngine.log = _logWrite;
    super.initState();
    _inset = double.tryParse(Uri.base.queryParameters['inset'] ?? '') ?? 0;
    WidgetsBinding.instance.addObserver(this);
    // The lock was already read in `main()`, before the first frame. It is not
    // read a second time here: a second mark of the same name is what made
    // `runApp` read as negative.
    // The first frame the framework paints. What the screen holds at that
    // frame is marked separately, as 'content ready'.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      startupMark('first frame');
    });
    // The eye's stored state is read before the first frame, so a man who
    // left the figures hidden opens the app to hidden figures rather than to
    // one frame of his balances.
    FiguresPrivacy.load();
    _store.uiLang = widget.lang;
    _store.lightTheme = widget.palette.bright;
    _store.accent = widget.accentId;
    _lastAccent = _store.accent;
    _store.addListener(_watchAccent);
    _store.addListener(_watchContent);
    _watchContent();
    // A saved choice is what he sees, unless this URL asked for a mode.
    final Map<String, String> q = Uri.base.queryParameters;
    final bool askedLang = q.containsKey('lang');
    final bool askedTheme = q.containsKey('theme');
    Reminders.init(lang: _store.uiLang);
    SharedPreferences.getInstance().then((SharedPreferences prefs) {
      // A stored value of the wrong type throws out of getBool, and a throw
      // here escapes as an uncaught error on the launch path. A launch reads
      // what it can and treats anything else as "not seen yet".
      bool seen = false;
      try {
        seen = prefs.getBool(_kOnboarded) ?? false;
      } catch (_) {
        seen = false;
      }
      if (!mounted) return;
      setState(() => _onboarded = reviewNoTour || (seen && !reviewOnboard));
    });
    // A session means the account is the source of truth, and the first frame
    // is drawn before it has been read. The flag is set here, before that
    // frame, so no screen can say "you have nothing" while the answer is still
    // on its way.
    // A shape only when there is nothing to draw: the first launch, an empty
    // device, or a phone whose cache holds no rows. A phone with his rows on it
    // opens on them.
    if (hasSupabaseSession && !_store.hasLocalRows) {
      _store.accountLoading = true;
    }
    Future<void>.value().then((_) async {
      // The account's database, when there is a session. The cache is already
      // what the screens are reading by now, so this is a background refresh
      // rather than a wait: nothing on a screen blocks on the network.
      if (hasSupabaseSession) {
        // A restored session is the account, from this launch on: no token, no
        // document, and the engine is what reads and writes.
        await _store.enterDatabaseMode();
        _store.engineFactory = buildEngine;
        // Not waited for: everything below this line is the launch's own work,
        // and holding it behind the network is what made a slow answer look
        // like a slow app. The one thing taken from the answer is the row the
        // startup table needs to explain a launch that opened on a shape.
        unawaited(
          _store.connectAccount().then((bool _) {
            startupMark(
              'sync: ${_store.lastSyncError.isEmpty ? 'ok' : 'err'} · '
              '${_store.lastPullRows} rows · cache ${_store.cacheNote}',
            );
          }),
        );
      } else {
        // A stored flag is not a session. The client starts after the first
        // frame, so it is asked here, once it is up: if it holds no session
        // either, this phone is signed out and the gate comes back with the
        // reason. Opening the shell on a flag was how an account with 89
        // entries was drawn as an account with none.
        await startSupabase();
        if (hasSupabaseSession) {
          // The session was not ready when the first frame was drawn - the
          // client starts without being awaited - so the branch above was
          // skipped. Without this second look the app opened in the shell with
          // a stored session flag and no engine at all: no pull, no error, an
          // empty Home, and a "synced" line over nothing. The web never hit it
          // because its storage answers synchronously.
          await _store.enterDatabaseMode();
          _store.engineFactory = buildEngine;
          unawaited(
            _store.connectAccount().then((bool _) {
              startupMark(
                'sync (late): ${_store.lastSyncError.isEmpty ? 'ok' : 'err'} · '
                '${_store.lastPullRows} rows · cache ${_store.cacheNote}',
              );
            }),
          );
        } else if (_store.session == 'account' && _store.accountToken.isEmpty) {
          await _store.endExpiredSession();
        }
      }
      // The session can arrive after both looks above, and a link is how: a
      // confirmation or magic link lands with the tokens in the URL, and the
      // client that reads them is the one started unawaited at the top of
      // main(). Waiting on a second start does not help - it is already
      // running, so the await returns before the session exists, and the app
      // stays in guest mode while holding a real session: nothing syncs, the
      // first account he makes never reaches the server, and the next launch
      // waits on a read that was never going to run. So the client's own
      // stream is what decides, whenever the session shows up.
      try {
        _authSub ??= Supabase.instance.client.auth.onAuthStateChange.listen((
          AuthState state,
        ) {
          final bool arrived = state.event == AuthChangeEvent.signedIn ||
              state.event == AuthChangeEvent.initialSession ||
              state.event == AuthChangeEvent.tokenRefreshed;
          if (!arrived || state.session == null || _store.databaseMode) return;
          _store.enterDatabaseMode().then((_) {
            _store.engineFactory = buildEngine;
            unawaited(_store.connectAccount());
          });
        });
      } catch (_) {
        // No client at all: a build without an account is still a usable app.
      }
      if (!askedLang) _store.uiLang = _store.data.settings.lang;
      if (!askedTheme)
        _store.lightTheme = _store.data.settings.theme == 'light';
      // Review entry points for the two new states.
      final Map<String, String> rq = Uri.base.queryParameters;
      if (reviewRemindAsk) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final BuildContext? askCtx = _navKey.currentContext;
          if (askCtx == null) return;
          showReminderAsk(
            askCtx,
            p: _store.lightTheme ? Palette.light : Palette.dark,
            t: MoneyStrings(_store.uiLang),
          );
        });
      }
      if (rq['gate'] == '1') _store.session = '';
      // Design review of the screens behind the gate, on the seed. The seed is
      // built here and nowhere else, so no launch can start on it.
      if (rq['demo'] == '1') {
        _store.loadDemo();
        _store.session = 'account';
      }
      // Review hooks for the states a real user meets on day one, which the
      // gate otherwise hides. Each one only arranges what is already there; no
      // launch without the flag can start in any of them.
      if (rq['empty'] == '1' || rq['empty'] == 'all') {
        _store.loadDemo();
        _store.session = 'account';
        if (rq['empty'] == 'all') {
          _store.reviewEmptyAll();
        } else {
          _store.reviewEmptyMonth();
        }
      }
      if (rq['lock'] == '1') {
        if (rq['demo'] != '1' && rq['empty'] == null) {
          _store.loadDemo();
          _store.session = 'account';
        }
        unawaited(
          appLock.setPasscode('123456').then((_) {
            // setPasscode saves and turns the lock on; it opens the app as part
            // of setting it, so the review state re-locks straight after.
            appLock.lockForReview();
          }),
        );
      }
      if (rq['verify'] == '1') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final BuildContext? c = _navKey.currentContext;
          if (c == null) return;
          showVerifyPage(c, store: _store, gate: true);
        });
      }
      // Review hook: ?pending=1 shows the queued state - the Home line and the
      // word on the Activity row - on the seed, with nothing sent anywhere.
      if (rq['pending'] == '1') {
        if (rq['demo'] != '1') _store.loadDemo();
        _store.reviewQueueOne();
      }
      // Review hook: ?hero=over|left draws the Home hero for a design check.
      if (reviewHero.isNotEmpty) _store.loadHeroReview(reviewHero);
      if (reviewProfileName.isNotEmpty) {
        _store.data.settings = _store.data.settings.copyWith(
          name: reviewProfileName,
        );
      }
      if (reviewVerified) _store.accountVerified = true;
      // Review hook: ?theme=light|dark, so a screen can be looked at in the
      // theme it will be seen in rather than only the harness default.
      if (rq['theme'] == 'light' || rq['theme'] == 'dark') {
        // A URL is a way to look at the app, not a change to his settings: the
        // theme is applied for this launch and not written to his document.
        _store.previewTheme(rq['theme'] == 'light');
      }
      // Review hook: ?document=/file.json draws an account document that was
      // read elsewhere, so the read can be checked against real rows.
      final String docPath = rq['document'] ?? '';
      if (docPath.isNotEmpty) {
        http
            .get(Uri.parse(docPath))
            .then((http.Response r) {
              if (r.statusCode != 200) return;
              final dynamic j = jsonDecode(r.body);
              if (j is Map<String, dynamic>) _store.applyAccountDocument(j);
            })
            .catchError((Object _) {});
      }
      // Review hook: ?lock=1 sets a passcode and locks, so the lock screen can
      // be looked at without one being on the phone.
      // Review hook: pretend the account is connected, so the signed-in-only
      // parts of Settings can be looked at. It never calls the account.
      if (rq['signedin'] == '1') {
        _store.accountToken = 'review';
        _store.accountEmail = 'you@example.com';
      }
      if (rq['lock'] == '1') {
        // `&bio=1` turns the fingerprint on as well, so the state where it is
        // offered before the keypad can be looked at.
        appLock
            .setPasscode('123456', withBio: rq['bio'] == '1')
            .then((_) => appLock.lockNow());
      }
      // The badge comes from the account's own record, so a launch asks it
      // once, whether or not the ledger could be read.
      if (_store.accountToken.isNotEmpty && _store.accountToken != 'review') {
        _store.refreshAccountRecord();
      }
      // The phone's bill notices are rebuilt from the bills on every launch, so
      // they survive a reboot and follow anything paid or paused elsewhere.
      _store.syncBillReminders();
      // The same for installments: their notices are rebuilt from the plans on
      // every launch, on their own slots, so neither family can silence the
      // other.
      _store.syncInstallmentReminders();
      // Says it once, so a ledger that came back smaller is not a mystery.
      if (_store.demoCleared)
        _store.showToast(MoneyStrings(_store.uiLang).demoClearedNote);
      if (reviewAddGoal) {
        _store.saveGoal(
          Goal(
            id: _store.nextGoalId(),
            name: 'Trip to Alexandria',
            saved: 3000,
            target: 9000,
          ),
        );
      }
      if (reviewMultiCurrency) {
        _store.data.accounts.add(
          Account(
            id: _store.nextAccountId(),
            name: 'HSBC London',
            kind: 'bank',
            opening: 1200,
            currency: 'USD',
          ),
        );
        _store.data.entries.add(
          Entry(
            id: _store.nextEntryId(),
            date: '${_store.data.month}-05',
            amount: 300,
            type: 'out',
            categoryId: 'flights',
            accountId: 'a4',
            merchant: 'British Airways',
            month: _store.data.month,
            time: '10:00',
          ),
        );
      }
      if (reviewAddEntry.isNotEmpty) {
        // The same store call the sheet's Save makes.
        final DateTime n = DateTime.now();
        final String day =
            '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
        _store.upsertEntry(
          Entry(
            id: _store.nextEntryId(),
            date: day,
            amount: 480,
            type: reviewAddEntry,
            categoryId: reviewAddEntry == 'out'
                ? 'c1'
                : (reviewAddEntry == 'in' ? 'c6' : ''),
            accountId: _store.data.accounts.isEmpty
                ? ''
                : _store.data.accounts.first.id,
            toAccountId:
                reviewAddEntry == 'xfer' && _store.data.accounts.length > 1
                ? _store.data.accounts[1].id
                : '',
            merchant: reviewAddEntry == 'xfer' ? '' : 'Groceries run',
            month: day.substring(0, 7),
            time:
                '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
          ),
        );
      }
      if (reviewVerifyOpen) {
        // The real flow always arrives with the address the account was made
        // with; the demo store has none, so the capture shows that address.
        _store.data.settings = _store.data.settings.copyWith(
          email: 'you@example.com',
        );
      }
      if (reviewMonthStart > 0) {
        await _store.setMonthStart(reviewMonthStart);
      }
      if (reviewPayRent) {
        final String account = _store.data.accounts.isEmpty
            ? ''
            : _store.data.accounts.first.id;
        final DateTime now = DateTime.now();
        final String date =
            '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final Bill rent = Bill(
          id: _store.nextBillId(),
          name: 'Rent',
          amount: 3000,
          sub: false,
          day: now.day,
          paidMonths: const <String>[],
          skippedMonth: '',
          paused: false,
          accountId: account,
        );
        await _store.upsertBill(rent);
        await _store.payBill(
          rent,
          accountId: account,
          amount: 3000,
          date: date,
        );
      }
      if (reviewAddBillDay <= 0) return;
      // Same store call the sheet's Save button makes, so a capture proves the
      // day order and the hero total rather than a separate drawing path.
      _store.upsertBill(
        Bill(
          id: _store.nextBillId(),
          name: 'Electricity',
          amount: 320,
          sub: false,
          day: reviewAddBillDay,
          paidMonths: const <String>[],
          skippedMonth: '',
          paused: false,
          accountId: _store.data.accounts.isEmpty
              ? ''
              : _store.data.accounts.first.id,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // The whole app listens to the store, so a theme or language change
    // repaints every route, including the page behind an open sheet.
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        _store,
        appLock,
        FiguresPrivacy.hidden,
      ]),
      builder: (BuildContext context, Widget? _) => MaterialApp(
        navigatorKey: _navKey,
        title: 'Moneyday',
        debugShowCheckedModeBanner: false,
        // Material's own dialogs - the date and time pickers - take their words
        // from here. Without this the app spoke Arabic and its pickers did not.
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          // Material's words in the app's language, its numbers in the app's
          // digits: one numeral convention across the whole product.
          LatinDigitsLocalizationsDelegate(),
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
        locale: _store.uiLang == 'ar' ? const Locale('ar') : const Locale('en'),
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: kFont,
          scaffoldBackgroundColor: Colors.transparent,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kAccent,
            brightness: _store.lightTheme ? Brightness.light : Brightness.dark,
          ),
        ),
        home: AnimatedBuilder(
          animation: _store,
          builder: (BuildContext context, Widget? _) {
            // The lock comes before everything, including the gate: a locked app
            // shows nothing about what is inside.
            // Only an account holder has a passcode: guest mode has nothing
            // behind a lock, so a guest who backgrounds the app comes back to it
            // open rather than to a passcode screen he never set.
            // The lock runs in the browser too. The passcode is the lock there;
            // the fingerprint row is hidden because a tab has none.
            if (appLock.loaded &&
                appLock.on &&
                !appLock.unlocked &&
                _store.session == 'account') {
              final MoneyStrings t = MoneyStrings(_store.uiLang);
              return MoneyScope(
                palette: _store.lightTheme ? Palette.light : Palette.dark,
                strings: t,
                rtl: t.ar,
                store: _store,
                child: LockPage(
                  lock: appLock,
                  palette: _store.lightTheme ? Palette.light : Palette.dark,
                  strings: t,
                ),
              );
            }
            // The tour comes before the gate: a first run explains the app, then
            // asks him to sign in or try it as a guest. Never the other way round.
            if (!kIsWeb && !_onboarded) {
              final MoneyStrings t = MoneyStrings(_store.uiLang);
              return MoneyScope(
                palette: _store.lightTheme ? Palette.light : Palette.dark,
                strings: t,
                rtl: t.ar,
                store: _store,
                child: OnboardingPage(
                  store: _store,
                  onDone: (bool finished) async {
                    final SharedPreferences prefs =
                        await SharedPreferences.getInstance();
                    await prefs.setBool(_kOnboarded, true);
                    if (!mounted) return;
                    // The tour ends at the gate, not inside the app: there is no
                    // ledger yet, and nothing to log an entry against.
                    setState(() => _onboarded = true);
                    // The one self-started permission ask in the app: reminders
                    // need notifications, and a man who never makes a bill would
                    // otherwise never be asked. It says nothing after this.
                    if (!mounted) return;
                    final BuildContext? askCtx = _navKey.currentContext;
                    if (askCtx == null) return;
                    final Palette askP = _store.lightTheme
                        ? Palette.light
                        : Palette.dark;
                    final MoneyStrings askT = MoneyStrings(_store.uiLang);
                    await showReminderAsk(askCtx, p: askP, t: askT);
                  },
                ),
              );
            }
            // The gate: until he signs in or chooses guest, the app does not open.
            if (!_store.loaded || _store.atGate) {
              final MoneyStrings t = MoneyStrings(_store.uiLang);
              return MoneyScope(
                palette: _store.lightTheme ? Palette.light : Palette.dark,
                strings: t,
                rtl: t.ar,
                store: _store,
                child: SignInPage(store: _store, gate: true),
              );
            }
            Widget shell = kIsWeb
                ? WebShell(store: _store, initialTab: widget.initialTab)
                : Shell(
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
            // Motion is part of the app, not a preference of the phone: a
            // device with "remove animations" switched on would otherwise open
            // every screen, every sheet and every count instantly, and the app
            // would read as dead - which is exactly what he reported. So the
            // flag is cleared here, once, for everything below it. This is his
            // recorded decision, taken after the tester flagged it: animations
            // stay on for everyone. It is deliberate, not an oversight, and it
            // is not to be removed without him saying so.
            final MediaQueryData base = MediaQuery.of(context);
            MediaQueryData m = base.copyWith(disableAnimations: false);
            if (_inset > 0) {
              m = m.copyWith(
                padding: m.padding.copyWith(bottom: _inset),
                viewPadding: m.viewPadding.copyWith(bottom: _inset),
              );
            }
            shell = MediaQuery(data: m, child: shell);
            // The panel's three things - maintenance, the announcement strip and
            // a new build - sit above the shell and below the lock, so a locked
            // app shows none of them.
            //
            // A browser is not a phone: the web app is served fresh every time
            // it is opened, so there is nothing to install and a card offering a
            // build would be offering a download of the page he is already
            // looking at. The updater is the phone's alone.
            if (kIsWeb) return shell;
            return UpdateGate(
              palette: _store.lightTheme ? Palette.light : Palette.dark,
              ar: _store.uiLang == 'ar',
              child: shell,
            );
          },
        ),
      ),
    );
  }
}
