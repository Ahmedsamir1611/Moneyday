import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:characters/characters.dart';

import 'package:flutter/foundation.dart' show ChangeNotifier, visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';

import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';
import 'account_scope.dart';
import 'attachments.dart';
import 'avatar_store.dart';
import 'picture_cache.dart';
import 'picture_store.dart';
import 'supabase.dart';
import 'auth_supabase.dart';
import 'ids.dart';
import 'installment.dart';
import 'api.dart';
import 'balance_rule.dart';
import 'coerce.dart' as coerce;
import 'display_cache.dart';
import 'format.dart';
import 'models.dart';
import 'period.dart';
import 'prefs_view.dart';
import 'ledger.dart';
import 'local_cache.dart';
import 'projection.dart';
import 'profile_remote.dart';
import 'remote.dart';
import 'row_map.dart';
import 'sync_engine.dart';
import 'auto_notice.dart';
import 'reminders.dart';
import 'automation.dart';
import 'banks.dart';
import 'sms_ledger.dart';
import 'sync.dart';
import 'sms_parse.dart';
import 'taxonomy.dart';

/// Where the background write stands.
enum SyncState { idle, syncing, failed }

/// Local cache with the web app's seven key names. On web the browser keeps
/// them under a `flutter.` prefix, so this build holds its own copy in the same
/// browser rather than reading the web app's keys directly; the account is the
/// source of truth once the read path lands.
class MoneyStore extends ChangeNotifier {
  static const String kSettings = 'money-tracker.settings.v1';
  static const String kDemo = 'money-tracker.demo.v1';
  static const String kEntries = 'money-tracker.entries.v1';
  static const String kAccounts = 'money-tracker.accounts.v1';
  static const String kCategories = 'money-tracker.categories.v1';
  static const String kBudgets = 'money-tracker.budgets.v1';
  static const String kGoals = 'money-tracker.goals.v1';
  static const String kBills = 'money-tracker.bills.v1';

  /// What the automation has learned: one record per sender, the account it
  /// writes into, the messages it could not read, and which message became
  /// which entry.
  static const String kSms = 'money-tracker.sms.v1';
  static const String kAutoCleanupSeen = 'money-tracker.autoCleanupSeen.v1';

  /// What the app opens on. Empty means the gate: sign in, or choose guest.
  static const String kSession = 'money-tracker.session.v1';

  /// Guest entries he asked to keep when he signed in, held until the account
  /// can take them. Nothing here has reached the server.
  static const String kPending = 'money-tracker.pending-upload.v1';

  /// The session the server handed back, so a signed-in device opens signed in
  /// without asking him to type the password on every launch.
  static const String kToken = 'money-tracker.session-token.v1';

  /// Who the session belongs to, and what that address proved. Kept beside the
  /// token so a restart opens as the same person, badge included.
  /// The automation's banks: senders, apps, rules, switches and the account
  /// each one writes into. One entry per bank, as the page shows them.
  static const String kAuto = 'money-tracker.automation-banks.v1';

  /// His name as this device holds it. It is the device's own record, not part
  /// of the account payload, so a refresh or a save cannot overwrite it with an
  /// empty value from the server.
  static const String kProfile = 'money-tracker.profile.v1';


  static const String kEmail = 'money-tracker.account-email.v1';

  /// Whether the currency on this device is his choice or still the country's
  /// default. A default follows the country; a choice never moves.
  static const String kCurrencyChosen = 'money-tracker.currency-chosen.v1';
  static const String kVerified = 'money-tracker.account-verified.v1';

  /// Set while the phone's own copy could not be written. It is kept on disk so
  /// a phone that failed a save and was closed still says so when it opens: the
  /// rows that did not land are gone by then, and a silence would read as "it
  /// saved fine".
  static const String kSaveFailed = 'money-tracker.save-failed.v1';

  static const List<String> allKeys = <String>[
    kSettings,
    kEntries,
    kAccounts,
    kCategories,
    kBudgets,
    kGoals,
    kBills,
  ];

  MoneyStore() {
    active = this;
  }

  /// The one store this app runs on, so a shared control can reach it without
  /// threading a parameter through every screen.
  static MoneyStore? active;

  /// The store starts with nothing in it. The sample ledger is not a starting
  /// value: a store that began on the seed could carry it into an account
  /// through the sign-in merge, and one build did exactly that. [loadDemo] is
  /// the only way the seed is ever built, and only the review path calls it.
  MoneyData data = emptyData();
  bool usingDemoData = false;
  /// True when a value on the phone is sealed and this account's key could not
  /// open it. The rows are still there and nothing was deleted; the screen says
  /// so instead of showing an empty account.
  bool localLocked = false;

  bool loaded = false;
  String syncState = 'local';

  /// '' until he signs in or picks guest; then 'account' or 'guest'. Saved, so
  /// the app opens in the same place next launch.
  String session = '';

  bool get atGate => session.isEmpty;

  /// True while the app is running as a trial: no account, no server, and a
  /// document of its own on this device.
  bool get trial => session == 'guest';

  /// Where a trial document lives. Every key a trial writes carries this
  /// prefix, so nothing it saves can land on an account's key and be read by a
  /// signed-in launch later.
  static const String kTrialPrefix = 'trial:v1:';

  /// The key a document field is written under for the session running now.
  String docKey(String base) => trial ? '$kTrialPrefix$base' : base;

  /// Entries made in guest mode that he chose to keep at sign-in. They sit on
  /// this device only: no request has been made for them.
  List<Entry> pendingEntries = <Entry>[];

  /// The automation's own memory. It is the same model the Accounts list
  /// draws: an account made here is an account there.
  SmsLedger sms = SmsLedger();
  int get pendingCount => pendingEntries.length;

  /// The pill the shell shows for a moment after a delete, same as the web
  /// app's toast: 2.4s, then gone.
  String toast = '';

  /// What the app is drawing with. Settings changes these, and the root rebuild
  /// redraws every screen, so a theme or language choice takes effect at once.
  bool lightTheme = false;
  String _uiLang = 'en';

  /// The interface language, and the digit shape with it: one place sets both,
  /// so a screen can never print Arabic words with Latin figures.
  String get uiLang => _uiLang;
  set uiLang(String v) {
    _uiLang = v;
    setNumeralsForLanguage(v);
  }

  /// The accent he picked, by the web app's own name for it.
  String accent = 'indigo';

  /// The session the server handed back, kept in memory only for now.
  String accountToken = '';
  String accountEmail = '';
  bool accountVerified = false;

  /// Signed in means the app has a session, not that it holds a token.
  ///
  /// Two answers to this question is what he hit: on a Supabase device the
  /// token is deliberately empty (nothing is invented for the old server), so
  /// asking for a token said "not signed in" on Home while Settings, which
  /// reads the stored profile, said he was. One source now: the session.
  bool get signedIn => accountToken.isNotEmpty || session == 'account';

  /// Puts the sample ledger in, for looking at the screens without data.
  ///
  /// Nothing but the design-review path calls this. A store holding the seed
  /// refuses to send any of it: [loadFromAccount] drops it before the merge and
  /// [pushToAccount] returns early while it is in place.
  void loadDemo() {
    data = demoData();
    usingDemoData = true;
    loaded = true;
    notifyListeners();
  }

  /// Review only: draws a document read from the account without a sign-in, so
  /// the read can be checked against real rows. Nothing calls this on a phone;
  /// the URL that triggers it is a review hook in main.dart.
  void applyAccountDocument(Map<String, dynamic> raw) {
    final dynamic inner = raw['data'];
    final Map<String, dynamic> decoded = decodePayload(
      inner is Map<String, dynamic> ? inner : raw,
    );
    noteAccountCopy(decoded);
    data = fromPayload(decoded);
    usingDemoData = false;
    loaded = true;
    session = 'account';
    notifyListeners();
  }

  /// Review only: the ledger behind the Home hero design check.
  ///
  /// 'over' is a period that has spent more than it earned. 'left' is the same
  /// ledger with money left. The figures are made up for the design check; no
  /// real account's numbers are baked into the source.
  void loadHeroReview(String mode) {
    final String m = currentMonth();
    final bool over = mode != 'left';
    final double opening = over ? 2000.0 : -1500.0;
    final double spent = over ? 12000.0 : 8000.0;
    data = MoneyData(
      settings: Settings(monthStart: 25),
      month: periodKeyOf(DateTime.now(), 25),
      accounts: <Account>[
        Account(
          id: 'a1',
          name: 'Cash',
          kind: 'cash',
          opening: opening,
          currency: 'EGP',
        ),
      ],
      categories: treeCategories(),
      entries: <Entry>[
        Entry(
          id: '1',
          date: '$m-10',
          amount: 10000,
          type: 'in',
          categoryId: 'salary',
          accountId: 'a1',
          merchant: 'Salary',
          month: m,
          time: '09:00',
        ),
        Entry(
          id: '2',
          date: '$m-12',
          amount: spent,
          type: 'out',
          categoryId: 'groceries',
          accountId: 'a1',
          merchant: 'Groceries',
          month: m,
          time: '18:00',
        ),
      ],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
    );
    usingDemoData = false;
    loaded = true;
    session = 'account';
    notifyListeners();
  }

  /// Reads the account's own record and takes the verified badge from it.
  ///
  /// Verification is the server's to state. The device keeps a cache so the
  /// badge survives a launch with no network, but the cache can only ever agree
  /// with the server: a record that says verified turns it on, a record that
  /// says otherwise turns it off, and a record that does not carry the field at
  /// all leaves the cache alone. A ledger payload never touches it.
  Future<void> refreshAccountRecord() async {
    if (databaseMode) {
      // The account's own database is the record now. The old server does not
      // know these accounts, so asking it for the record got a 401 on every
      // refresh and the verified badge stopped moving after sign-in: it was
      // whatever the sign-in said, for ever.
      if (!hasSupabaseSession) return;
      final bool verified = supabaseEmailVerified;
      if (data.settings.emailVerified == verified &&
          accountVerified == verified) {
        return;
      }
      accountVerified = verified;
      data.settings = data.settings.copyWith(emailVerified: verified);
      await persistIdentity();
      notifyListeners();
      return;
    }
    if (accountToken.isEmpty) return;
    final MeResult me = await const MoneyApiClient().fetchMe(accountToken);
    if (!me.ok) return;
    if (me.hasVerified) {
      accountVerified = me.verified;
      await persistIdentity();
    }
    if (me.email.isNotEmpty && me.email != accountEmail) {
      accountEmail = me.email;
      await persistIdentity();
    }
    if (data.settings.emailVerified != accountVerified) {
      data.settings = data.settings.copyWith(emailVerified: accountVerified);
      notifyListeners();
    }
  }

  /// Sets the device document aside when the account signing in is not the one
  /// it came from, so no account ever inherits another's ledger.
  ///
  /// Returns null when the document may be merged (it is this account's, or it
  /// was just set aside), or a sentence to show when the copy could not be
  /// written - in which case nothing is cleared and nothing is merged.
  Future<String?> scopeDocumentToAccount() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String account = accountEmail.trim().toLowerCase();
    if (account.isEmpty) return null;
    final String owner = prefs.getString(kDocOwner) ?? '';
    // The address the phone held before this sign-in, not the one it is being
    // signed in with: persisting the identity overwrites the stored address,
    // and comparing the new one with itself called every phone its own.
    final String lastAddress = addressBeforeSignIn;
    // The document and the row cache both belong to the account that wrote
    // them. The cache is the one that showed a second account the first one's
    // money, so it is held to the same rule as the document.
    final List<String> keys = <String>[...allKeys, ...LocalCache.allKeys];
    // Only rows count as something to protect. The cache's schema number and
    // watermarks are on every phone that ever synced, including one holding
    // nothing, and reading them as "another account's ledger" is what left a
    // sign-in stuck: the cache was set aside, the store was marked unloaded,
    // and nothing ever loaded it again.
    final bool hasRows =
        allKeys.any((String k) => prefs.get(k) != null) ||
        LocalCache.hasRows(prefs);
    final OwnerVerdict verdict = ownerVerdict(
      stored: owner,
      lastAddress: lastAddress,
      account: account,
      hasDocument: hasRows,
    );
    if (verdict == OwnerVerdict.same) {
      // Its own document: stamp it with the owner it was matched by, so the
      // next account on this phone is compared against a real owner rather
      // than against the address the last sign-in happened to leave behind.
      if (owner.isEmpty) await prefs.setString(kDocOwner, account);
      await _applyAttachmentScope();
      return null;
    }
    if (verdict == OwnerVerdict.adopt) {
      await prefs.setString(kDocOwner, account);
      await _applyAttachmentScope();
      return null;
    }
    // Nothing is cleared while a write is still waiting to be sent. The queue
    // lives in memory on the account - nothing of it is on the disk - so this
    // is the same read sign-out makes. Reading the disk key here was the same
    // guard pointed at a key that no longer exists: it always saw an empty
    // queue, and a switch could take an unsent change with it.
    final int queued = ledgerCache?.outbox.length ?? 0;
    if (queued > 0) {
      return uiLang == 'ar'
          ? 'فيه $queued تغيير لسه ما وصلش للسيرفر. لازم يترفع قبل ما تدخل بحساب تاني.'
          : '$queued change(s) have not reached the server yet. They have to be sent before another account can open on this phone.';
    }
    // Another account's document. Keep it whole, in its own key, and read it
    // back before anything is removed: a copy that cannot be read is not a copy.
    // Nothing of the other account's is kept on this phone. The account is the
    // only copy of its own ledger, so a cache that is not its own is cleared
    // rather than stored: there is nothing here to come back to, and everything
    // it needs is read from the account on the way in.
    for (final String key in keys) {
      await prefs.remove(key);
    }
    // And the first-frame copy: another account never draws this one's rows.
    await DisplayCache.clear(prefs);
    ledgerCache = null;
    data = emptyData();
    _profileName = '';
    _profileNameEn = '';
    // The picture's key is the one profile field the phone kept beside the
    // session rather than in the account's rows, so clearing the name is not
    // enough: a key left in memory here is how the next account opened on the
    // first one's photo, and the save that follows would write it back.
    _avatarKey = '';
    clearPictureCache();
    await prefs.remove(kProfile);
    // The store is empty but it is open: the caller reads the (now empty)
    // cache and syncs this account's rows. Leaving it unloaded held the app on
    // the gate with no error, because nothing ever set it back.
    loaded = true;
    demoCleared = false;
    serverRev = -1;
    _lastRemote = <String, dynamic>{};
    settingsChanged.clear();
    await prefs.setString(kDocOwner, account);
    await _applyAttachmentScope();
    notifyListeners();
    return null;
  }

  /// Puts the picture store on the account whose document this phone holds.
  ///
  /// The scope follows the document's owner, not the live session: a sign-out
  /// leaves his own pictures visible because the phone is still his, and the
  /// next account to open on it reads a different folder. Called wherever the
  /// owner can change - a launch, a sign-in, a sign-out - so no screen ever
  /// draws a picture out of the account that happens to be live.
  Future<void> _applyAttachmentScope() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String owner = (prefs.getString(kDocOwner) ?? '').trim();
    setAttachmentScope(
      attachmentScopeFor(owner.isNotEmpty ? owner : accountEmail),
    );
  }

  /// The account's copy as it was last read, in its own shapes. It is what
  /// says whether a row belongs to the web app and must be left exactly as it
  /// is: this app can read those rows now, but writing them back in its own
  /// shape would change a file the web app owns. A row is only ever written by
  /// the app that made it.
  Map<String, dynamic> _lastRemote = <String, dynamic>{};

  /// Remembers the account's copy as it was read, so [localPayloadForAccount]
  /// can tell which rows belong to the web app and leave them alone.
  void noteAccountCopy(Map<String, dynamic> decoded) => _lastRemote = decoded;

  /// True when the account holds [id] under [key] as one of the web app's array
  /// rows. Such a row is shown and counted here, and left untouched on a save.
  bool _webRow(String key, String id) {
    final String serverKey = kServerKeys[key] ?? key;
    final dynamic list = _lastRemote[key] ?? _lastRemote[serverKey];
    if (list is! List) return false;
    for (final dynamic row in list) {
      if (row is List && row.isNotEmpty && '${row[0]}' == id) return true;
    }
    return false;
  }

  /// The ledger in the shape the account stores it, so it can be merged and
  /// sent.
  Map<String, dynamic> localPayloadForAccount() => <String, dynamic>{
    'settings': data.settings.toJson(),
    'entries': <Map<String, dynamic>>[
      for (final Entry e in data.entries)
        if (!_webRow('entries', '${e.id}') || _edited('entries', '${e.id}'))
          e.toJson(),
    ],
    'accounts': <Map<String, dynamic>>[
      for (final Account a in data.accounts)
        if (!_webRow('accounts', a.id) || _edited('accounts', a.id)) a.toJson(),
    ],
    'categories': <Map<String, dynamic>>[
      for (final Category c in data.categories) c.toJson(),
    ],
    'budgets': data.budgets,
    'goals': <Map<String, dynamic>>[
      for (final Goal g in data.goals)
        if (!_webRow('goals', g.id)) g.toJson(),
    ],
    'bills': <Map<String, dynamic>>[
      for (final Bill b in data.bills)
        if (!_webRow('bills', b.id)) b.toJson(),
    ],
  };

  /// The revision this device last read or wrote. A write names the revision it
  /// was based on; the account answers 409 when someone else wrote first.
  int serverRev = -1;
  static const String kRev = 'money-tracker.server-rev.v1';

  /// The web app's document is no longer written, to anyone.
  ///
  /// `moneyloops.pages.dev` answers with a page that says the app has moved to
  /// Android - there is no web app left to read a document, and this blob was
  /// what wrote over his data twice. The rows are the account now, and the pull
  /// reads the tables. The builder below is kept only for the phone's own local
  /// copy, which never leaves the device.
  Future<String?> pushToAccount([Map<String, dynamic>? alreadyRead]) async {
    return null;
  }



  /// True when the launch dropped demo rows that an earlier build had written
  /// into a real account. The page says so once, so the change is not silent.
  bool demoCleared = false;

  /// Reads a rescue copy back into the app, the way any other payload is read.
  /// Returns null when it worked, or what was wrong with it.
  Future<String?> restoreBackupPayload(String text) async {
    try {
      final dynamic decoded = jsonDecode(text);
      if (decoded is! Map) return 'That file is not a Moneyday backup.';
      final Map<String, dynamic> m = Map<String, dynamic>.from(decoded);
      if (m['entries'] == null && m['accounts'] == null) {
        return 'That file has no ledger in it.';
      }
      data = fromPayload(m);
      usingDemoData = false;
      accent = data.settings.accent;
      applyAccent(accentById(accent));
      // A restore brings accounts with it, and a bank the page can show is
      // made from each one, the same as on any other path that adopts data.
      seedAutoBanks();
      notifyListeners();
      await persist();
      return null;
    } catch (_) {
      return 'That file could not be read.';
    }
  }

  /// True when the session survived a restart but its token did not. The
  /// account panel offers one sign-in rather than looking signed out.
  bool accountNeedsReauth = false;

  /// The banks the automation reads, one per bank.
  AutoBook auto = AutoBook();

  /// Brings the bank list up to date with his accounts and the senders the
  /// reader has seen. Idempotent: it only ever adds what is missing and never
  /// moves a bank off the account he chose.
  /// A sender the phone holds messages from, added as a bank of his own.
  ///
  /// The catalog is not the world: a bank, a wallet or a card issuer he uses
  /// that we never listed still writes to his phone, and its messages were
  /// being read and then dropped because no bank claimed the sender. This is
  /// the way back from that - one tap, and the sender becomes a bank he can
  /// point at an account.
  Future<AutoBank> addBankForSender(String sender, {String name = ''}) async {
    final String key = senderKey(sender);
    final String slug = key
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final String id = 'custom:${slug.isEmpty ? 'sender' : slug}';
    final AutoBank b = auto.ensure(id, en: name.isEmpty ? sender : name);
    if (b.senders.isEmpty) b.senders.add(sender);
    // Ticking a sender on the picker says the sender becomes an account, so it
    // has to become one: a rule with no account writes nowhere, and the row it
    // catches would have no home. The same creation the importer does.
    if (b.accountId.isEmpty) {
      final String label = name.isEmpty ? sender : name;
      final Account made = Account(
        id: nextAccountId(),
        name: label,
        kind: 'bank',
        opening: 0,
        currency: data.defaultCurrency,
      );
      data.accounts.add(made);
      b.accountId = made.id;
    }
    seedAutoBanks();
    await persist();
    notifyListeners();
    return b;
  }

  void seedAutoBanks() {
    // A bank pointed at an account that is gone is a bank that writes nowhere:
    // it keeps its place on the page and says so, the way the web page does.
    for (final AutoBank b in auto.banks) {
      if (b.accountId.isNotEmpty &&
          !data.accounts.any((Account a) => a.id == b.accountId)) {
        b.accountId = '';
      }
    }
    for (final Account a in data.accounts) {
      final String bankId = _bankIdOf(a);
      if (bankId.isEmpty) continue;
      Bank? catalog;
      for (final Bank c in kBanks) {
        if (c.id == bankId) {
          catalog = c;
          break;
        }
      }
      final AutoBank b = auto.ensure(
        bankId,
        en: catalog?.en ?? a.name,
        ar: catalog?.ar ?? '',
      );
      if (b.accountId.isEmpty) b.accountId = a.id;
    }
    for (final SmsSource src in sms.sources) {
      AutoBank? b = auto.byId(_bankIdOfAccount(src.accountId));
      if (b == null) {
        final String hay = '${src.name} ${src.sender}'.toLowerCase();
        for (final Bank c in kBanks) {
          if (hay.contains(c.en.toLowerCase()) ||
              (c.ar.isNotEmpty && hay.contains(c.ar.toLowerCase()))) {
            b = auto.ensure(c.id, en: c.en, ar: c.ar);
            break;
          }
        }
      }
      if (b == null) continue;
      if (!b.accepts(src.sender)) b.senders.add(src.sender);
    }
  }

  String _bankIdOf(Account a) {
    if (a.icon.startsWith('assets/banks/')) {
      final String f = a.icon.split('/').last;
      return f.contains('.') ? f.substring(0, f.indexOf('.')) : f;
    }
    final String hay = a.name.toLowerCase();
    for (final Bank b in kBanks) {
      if (hay.contains(b.en.toLowerCase()) ||
          (b.ar.isNotEmpty && a.name.contains(b.ar)))
        return b.id;
    }
    return '';
  }

  /// The bank id an account belongs to, for the page to find its card.
  String bankIdOfAccount(String accountId) => _bankIdOfAccount(accountId);

  String _bankIdOfAccount(String accountId) {
    for (final Account a in data.accounts) {
      if (a.id == accountId) return _bankIdOf(a);
    }
    return '';
  }

  /// Which bank a message belongs to, by sender first and then by a name the
  /// message carries. Null when no bank claims it.
  AutoBank? autoBankFor(String sender, String body) =>
      auto.forMessage(sender, body);

  /// The bank card's own controls, each one a write-through so the page never
  /// shows a switch that has not taken.
  Future<void> setAutoAccount(String bankId, String accountId) async {
    final AutoBank? b = auto.byId(bankId);
    if (b == null) return;
    b.accountId = accountId;
    await saveAuto();
  }

  Future<void> setAutoSource(String bankId, {bool? sms, bool? notif}) async {
    final AutoBank? b = auto.byId(bankId);
    if (b == null) return;
    if (sms != null) b.sms = sms;
    if (notif != null) b.notif = notif;
    await saveAuto();
  }

  Future<void> removeAutoSender(String bankId, String sender) async {
    final AutoBank? b = auto.byId(bankId);
    if (b == null) return;
    b.senders.removeWhere(
      (String v) => v.toLowerCase() == sender.toLowerCase(),
    );
    await saveAuto();
  }

  Future<void> removeAutoBank(String bankId) async {
    auto.remove(bankId);
    await saveAuto();
  }

  /// Adds a bank from the catalog, or one he typed himself.
  Future<AutoBank> addAutoBank({
    String id = '',
    String en = '',
    String ar = '',
    String sender = '',
  }) async {
    final AutoBank b = auto.ensure(
      id.isEmpty
          ? 'custom:${en.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}'
          : id,
      en: en,
      ar: ar,
    );
    if (sender.isNotEmpty && !b.accepts(sender)) b.senders.add(sender);
    // A bank added here starts with reading switched off. The reader that used
    // to fill it was taken out of the app on 22 December, so a bank that began
    // switched on would be a switch with nothing behind it.
    await saveAuto();
    return b;
  }

  Future<void> saveAuto() async {
    settingsChanged.add('automation');
    notifyListeners();
    await persist();
  }

  /// True when the last write to storage failed, which is the one case the
  /// sheet shows the red not-saved alert.
  bool saveFailed = false;

  /// When the last failed write happened. Null when nothing has failed.
  DateTime? saveFailedAt;

  /// How many paid marks were dropped because no payment backed them. The Bills
  /// screen says the number once and clears it when he dismisses the line.
  int clearedPaidMarks = 0;

  /// Only the first save after launch reports cleared marks. After that the
  /// mirror is doing its ordinary job, and a mark it drops is one whose payment
  /// he just deleted, which he already watched happen.
  bool _paidMarksReported = false;

  /// Applies a theme for this launch only, without writing it to his settings.
  /// A review URL is a way to look at the app, not a change to his document.
  void previewTheme(bool light) {
    lightTheme = light;
    notifyListeners();
  }

  Future<void> setTheme(String theme) async {
    settingsChanged.add('theme');
    lightTheme = theme == 'light';
    data.settings = data.settings.copyWith(theme: theme);
    notifyListeners();
    await persist();
  }

  /// The default currency for new accounts and entries. It never rewrites an
  /// amount already recorded, and it never relabels an existing account.
  Future<void> setCurrency(String code) async {
    settingsChanged.add('cur');
    await _markCurrencyChosen();
    data.settings = data.settings.copyWith(currency: code);
    notifyListeners();
    await persist();
  }

  /// The country only picks the default currency; the currency stays its own
  /// setting, so choosing a country does not overwrite a currency he set.
  Future<void> setCountry(String code, {required String currency}) async {
    // Both keys travel: a country he picked is his choice, and the currency it
    // brought with it is part of the same choice.
    settingsChanged.add('country');
    settingsChanged.add('cur');
    await _markCurrencyChosen();
    data.settings = data.settings.copyWith(country: code, currency: currency);
    notifyListeners();
    await persist();
  }

  Future<void> _markCurrencyChosen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kCurrencyChosen, true);
  }

  /// The currency a new device reports in before he has chosen one: the one his
  /// country uses. Skipping onboarding used to leave the account's own default
  /// (USD) in place, so an Egyptian user's first account was recorded in
  /// dollars. A currency he chose is never overridden by this.
  Future<void> applyCurrencyDefault() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(kCurrencyChosen) ?? false) return;
    final String derived =
        kCountryCurrency[data.settings.country] ?? data.settings.currency;
    if (derived.isEmpty || data.settings.currency == derived) return;
    data.settings = data.settings.copyWith(currency: derived);
  }

  Future<void> setAccent(String accentId) async {
    settingsChanged.add('accent');
    accent = accentId;
    applyAccent(accentById(accentId));
    data.settings = data.settings.copyWith(accent: accentId);
    notifyListeners();
    await persist();
  }

  Future<void> setLang(String lang) async {
    // His language is his, not the account's default. Without this mark the
    // account's "en" wins at the next load and the app forgets the choice on
    // every launch - which for an Arabic-first user reads as the app losing him.
    settingsChanged.add('lang');
    uiLang = lang;
    // The digits follow the language, set here so no screen has to remember.
    setNumeralsForLanguage(lang);
    data.settings = data.settings.copyWith(lang: lang);
    notifyListeners();
    await persist();
  }

  /// The day his month starts on. The month he is looking at is re-read against
  /// the new boundary, so the screen he is on follows the setting instead of
  /// staying on a period that no longer exists under that name.
  /// How many saved payments took their bill's category the first time this
  /// ran. Reported, never silent: his data changed and he should know.
  int billCategoriesAdopted = 0;

  /// A payment made from a bill carries that bill's category. Entries saved
  /// before bills carried one take it now. Idempotent: an entry already in the
  /// bill's category is left alone, so running it again touches nothing.
  void adoptBillCategories() {
    if (data.bills.isEmpty || data.entries.isEmpty) return;
    final Map<String, String> byId = <String, String>{
      for (final Bill b in data.bills)
        if (b.categoryId.isNotEmpty) b.id: b.categoryId,
    };
    if (byId.isEmpty) return;
    int n = 0;
    for (int i = 0; i < data.entries.length; i++) {
      final Entry e = data.entries[i];
      final String? cat = byId[e.billId];
      if (cat == null || e.categoryId == cat) continue;
      data.entries[i] = e.withCategory(cat);
      n++;
    }
    billCategoriesAdopted = n;
  }

  /// His picture, or an empty string to go back to his initial.
  /// His name. Nothing is filled in for him: an empty string clears the field,
  /// and a value he types is what the app shows from then on.
  Future<void> setProfile({String? name, String? nameEn}) async {
    // One name, typed once. The other language's name follows the one he typed
    // for as long as it is untouched - empty, or still what the other name
    // used to be - and stops following the moment he writes something of his
    // own in it. Clearing it puts it back to following.
    final String before = data.settings.name.trim();
    String? filledEn = nameEn;
    if (name != null && nameEn == null) {
      final String currentEn = data.settings.nameEn.trim();
      final bool untouched = currentEn.isEmpty || currentEn == before;
      filledEn = untouched ? name : data.settings.nameEn;
    }
    data.settings = data.settings.copyWith(name: name, nameEn: filledEn);
    // Kept on the device in its own key as well as in settings: the settings
    // payload is the account's, and it carries neither field, so without this
    // a refresh or a relaunch read back as empty and the save looked lost.
    _profileName = name ?? _profileName;
    _profileNameEn = filledEn ?? _profileNameEn;
    // A name he typed here is a change of his, so it travels to the account.
    settingsChanged.add('name');
    settingsChanged.add('nameEn');
    notifyListeners();
    await persist();
  }

  Future<void> setMonthStart(int day) async {
    settingsChanged.add('monthStart');
    final int clamped = day < 1 ? 1 : (day > 28 ? 28 : day);
    data.settings = data.settings.copyWith(monthStart: clamped);
    data.month = periodKeyOf(DateTime.now(), clamped);
    notifyListeners();
    await persist();
  }

  /// Attach a message sender to an account, from the account end. The same
  /// join the sender end makes, so nothing downstream cares which way he came
  /// in: one account, one sender, no second account made.
  Future<void> linkSender(String sender, String accountId) async {
    final String key = senderKey(sender);
    if (key.isEmpty || accountId.isEmpty) return;
    final SmsSource? existing = sms.forSender(key);
    if (existing != null) {
      existing.accountId = accountId;
    } else {
      sms.sources.add(SmsSource(sender: key, accountId: accountId, name: ''));
    }
    notifyListeners();
    await persist();
  }

  /// The senders already attached to an account.
  List<String> sendersFor(String accountId) => sms.sources
      .where((SmsSource s) => s.accountId == accountId)
      .map((SmsSource s) => s.sender)
      .toList();

  /// Opens the app on the period that holds today.
  ///
  /// The month on screen used to be whatever the last write left in the
  /// document - the web app's calendar month - so on the 20th of December with
  /// a cycle that starts on the 25th, Home opened on 25 Dec - 24 Jan: the next
  /// cycle, at day 0, with nothing in it and no spending under "where it went".
  /// The period is derived from today and the start day, never carried over.
  void openOnCurrentPeriod() {
    data.month = periodKeyOf(DateTime.now(), data.settings.monthStart);
    periodPinned = false;
  }

  /// True once he has moved off the period that holds today by hand. While it
  /// is true the month stays where he put it: a resume must not pull the screen
  /// back to today's cycle under his finger.
  bool periodPinned = false;

  /// The calendar moved while the app stayed open.
  ///
  /// The period was worked out once, at launch, and nothing recomputed it: a
  /// phone that has been in the background since yesterday came back to
  /// yesterday's cycle. He opened the app at 01:10 on the 25th with a cycle
  /// that starts on the 25th and Home still showed 25 Nov - 24 Dec, "day 30 of
  /// 30, 0 days left". Called on every resume, and it does nothing at all when
  /// today's period is already the one on screen or when he has moved the month
  /// himself.
  void refreshPeriod() {
    if (periodPinned) return;
    final String today = periodKeyOf(DateTime.now(), data.settings.monthStart);
    if (today == data.month) return;
    data.month = today;
    notifyListeners();
  }

  /// Move the month he is looking at, and take every screen with it.
  Future<void> shiftMonth(int delta) async {
    if (delta == 0) return;
    // By hand, so it is his choice and a resume leaves it alone.
    periodPinned = true;
    data.month = shiftPeriodKey(data.month, delta);
    notifyListeners();
    await persist();
  }

  Timer? _toastTimer;

  void showToast(String message) {
    toast = message;
    notifyListeners();
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2400), () {
      toast = '';
      notifyListeners();
    });
  }

  final MoneyApi api = MoneyApi();

  Future<void> load({Map<String, Object?>? phone}) async {
    // `phone` is what the phone read before the engine was up. A signed-in
    // launch uses it and never touches the plugin on this path, which is where
    // the 69-77ms was going: `getInstance()` reads the whole preferences file,
    // the ledger included, and it was being awaited before the first frame.
    // Every other caller - a guest, a test, the sign-in path - passes nothing
    // and reads the phone exactly as before.
    final MapPrefs? early = phone == null ? null : MapPrefs(phone);
    final SharedPreferences? live =
        early == null ? await SharedPreferences.getInstance() : null;
    final PrefsView view = early ?? LivePrefs(live!);
    // The session comes first: it decides which namespace the document is read
    // from, so a trial never reads a key an account wrote.
    session = view.getString(kSession) ?? '';
    final Map<String, dynamic> raw = <String, dynamic>{
      'settings': _decode(view.getString(docKey(kSettings))),
      'entries': _decode(view.getString(docKey(kEntries))),
      'accounts': _decode(view.getString(docKey(kAccounts))),
      'categories': _decode(view.getString(docKey(kCategories))),
      'budgets': _decode(view.getString(docKey(kBudgets))),
      'goals': _decode(view.getString(docKey(kGoals))),
      'bills': _decode(view.getString(docKey(kBills))),
    };
    // The session comes first, because it decides what this device reads. A
    // guest's ledger is the document. A phone signed in to an account reads the
    // rows the last save projected, and only falls back to the document when
    // there are none - which is the phone that was upgraded with data on it and
    // has never saved since. That way the old document cannot sit on screen
    // beside the database, and nothing has to be deleted to make it so.
    if (session == 'account') {
      final PrefsView p = view;
      if (live != null) {
        for (final String key in <String>[...allKeys, kProfile]) {
          // The settings stay: a language, a theme and an accent are
          // preferences, not his ledger. Deleting them here is why a launch
          // drew English and the blue accent until the account answered, and
          // why the two reverted together.
          if (key == kSettings) continue;
          await live.remove(key);
        }
        // The ledger is not deleted: it carries the rows the account has not
        // taken yet, outbox included, and it is the only durable copy of a
        // write a refused sync left behind. Whose it is lives in kDocOwner,
        // and scopeDocumentToAccount sets it aside when the account differs.
      } else {
        // The same cleanup, on the phone's own copy of the file and after the
        // first frame: on a phone that has been signed in since an earlier
        // build it has already run, and it is not worth a frame.
        unawaited(_clearLegacyDocument());
      }
      data = emptyData();
      // What this phone last drew with, back on the first frame.
      final String? mineRaw = p.getString(kSettings);
      if (mineRaw != null && mineRaw.isNotEmpty) {
        try {
          final dynamic j = jsonDecode(mineRaw);
          if (j is Map<String, dynamic>) {
            data.settings = Settings.fromJson(j).copyWith(avatar: '');
          }
        } catch (_) {
          // A blob this build cannot read leaves the defaults.
        }
      }
      usingDemoData = false;
      demoCleared = false;
      // The SMS rules an earlier build kept on this phone move to the account:
      // read once here, written up with the profile on the next save, and the
      // keys deleted so nothing of his stays on the disk.
      final String? autoRaw = p.getString(kAuto);
      final String? smsRaw = p.getString(kSms);
      try {
        if (autoRaw != null) auto = AutoBook.fromJson(jsonDecode(autoRaw));
        if (smsRaw != null && jsonDecode(smsRaw) is Map<String, dynamic>) {
          sms = SmsLedger()..load(jsonDecode(smsRaw) as Map<String, dynamic>);
        }
      } catch (_) {
        // A blob this build cannot read leaves the rules empty rather than
        // guessing at them.
      }
      if (autoRaw != null || smsRaw != null) {
        settingsChanged.add('automation');
        // The rules are on the account now, so the copy on the phone goes. On
        // the launch path that write happens after the first frame: it is
        // cleanup, and the screen is already drawn from the account's copy.
        if (live != null) {
          await live.remove(kAuto);
          await live.remove(kSms);
        } else {
          unawaited(_clearLegacyAutomation());
        }
      }
      // A write that failed before the app was closed. Read here, so the first
      // frame after a restart carries the same warning the last one did.
      final String failedAt = p.getString(kSaveFailed) ?? '';
      saveFailed = failedAt.isNotEmpty;
      saveFailedAt = failedAt.isEmpty ? null : DateTime.tryParse(failedAt);
      accountToken = p.getString(kToken) ?? '';
      accountEmail = p.getString(kEmail) ?? '';
      await _applyAttachmentScope();
      addressBeforeSignIn = accountEmail.trim().toLowerCase();
      accountVerified = p.getBool(kVerified) ?? false;
      serverRev = p.getInt(kRev) ?? -1;
      // What the account last sent, on the screen at the first frame instead
      // of a shape. Display only: the ledger the engine pushes starts empty
      // below, so nothing in this copy has a path to the server.
      // A copy written before the lock is sealed here, so no plaintext of his
      // rows is left on the phone by the upgrade. When the plugin is not up on
      // the launch path the sealing waits for the next turn, after the frame.
      final String copyOwner = p.getString(kEmail) ?? '';
      if (live != null) {
        await DisplayCache.secure(live, owner: copyOwner);
      } else {
        unawaited(_sealDisplayCopy(copyOwner));
      }
      final Map<String, dynamic>? shown = await DisplayCache.read(
        p,
        owner: p.getString(kEmail) ?? '',
      );
      if (shown != null) {
        data = fromPayload(shown);
        cacheNote = 'hit · ${_copySize()}';
      } else {
        cacheNote = 'miss';
      }
      // The first frame is already on the cycle that holds today, whatever
      // month the last write left in the document.
      openOnCurrentPeriod();
      loaded = true;
      // This launch is signed in, so whatever a signed-out first frame found on
      // the disk is not this screen's state: the banner goes with it.
      localLocked = false;
      // The account is the store, from the first frame of this launch.
      databaseMode = true;
      _loadSmsReader(p);
      notifyListeners();
      return;
    }
    // The guest path reads and writes the document itself, so from here on the
    // plugin is the only reader there is.
    final SharedPreferences prefs = live ?? await SharedPreferences.getInstance();
    // Whose rows are on this phone. A session that is not the account the
    // device document came from reads nothing until it is set aside, so a
    // second account never sees the first one's ledger - not even for the
    // frame before the sync runs.
    final String signedIn = (prefs.getString(kEmail) ?? '').trim();
    final bool foreign =
        signedIn.isNotEmpty &&
        ownerVerdict(
              stored: prefs.getString(kDocOwner) ?? '',
              lastAddress: '',
              account: signedIn,
            ) ==
            OwnerVerdict.other;
    // Reading the cache goes through the phone's lock: a value that is sealed
    // and cannot be opened is reported, not turned into an empty table, and the
    // one-time move of his rows under the lock happens here, before the first
    // frame, so what he sees is the same rows he had before the upgrade.
    final CacheRead read = foreign
        ? CacheRead(Ledger())
        : await LocalCache.secure(prefs, account: signedIn);
    localLocked = read.locked;
    final Ledger cached = read.ledger;
    final bool hasCache =
        cached.visible('entries').isNotEmpty ||
        cached.visible('accounts').isNotEmpty;
    final bool any =
        !foreign &&
        raw.values.any((dynamic v) => v != null) &&
        (session != 'account' || !hasCache);
    if (any) {
      data = fromPayload(raw);
      // The document's own month is not today's period: the settings it carries
      // may not even be the account's yet.
      openOnCurrentPeriod();
      if (migrateToTree(data)) await _persistCategories();
      // Whether what is stored still starts from the demo seed. A saved entry
      // does not turn demo data into his data, so the header keeps saying so
      // until the API brings real numbers.
      usingDemoData = prefs.getString(kDemo) == '1';
      adoptBillCategories();
      if (billCategoriesAdopted > 0) await persist();
    } else {
      // No document on this device, but the ledger cache may hold what the
      // last save put there. This is the offline launch: the rows are read
      // through the same projection the sync uses, so a device that came up
      // from the cache shows the same numbers as one that pulled.
      if (cached.visible('entries').isNotEmpty ||
          cached.visible('accounts').isNotEmpty) {
        data = projectLedger(
          cached,
          settings: data.settings,
          month: data.month,
        );
      }
    }
    final String? autoRaw = prefs.getString(kAuto);
    if (autoRaw != null && autoRaw.isNotEmpty) {
      try {
        auto = AutoBook.fromJson(jsonDecode(autoRaw));
      } catch (_) {
        auto = AutoBook();
      }
    }
    _loadSmsReader(LivePrefs(prefs));
    accent = reviewAccent.isNotEmpty ? reviewAccent : data.settings.accent;
    applyAccent(accentById(accent));
    // Where this device left off, and anything guest mode kept for the account.
    sms = SmsLedger();
    final String? smsRaw = prefs.getString(kSms);
    if (smsRaw != null && smsRaw.isNotEmpty) {
      try {
        final dynamic j = jsonDecode(smsRaw);
        if (j is Map<String, dynamic>) sms.load(j);
      } catch (_) {
        // A blob this build cannot read starts the automation from empty
        // rather than from a guess.
      }
    }
    // A build before this one wrote messages into the ledger on its own. Its
    // map is the only record of which rows those were, so the list is built
    // from it and offered once, on the first launch that can show it.
    pendingAutoCleanup =
        (prefs.getString(kAutoCleanupSeen) ?? '').isEmpty &&
        sms.written.isNotEmpty;
    // A real account never holds the demo seed. What an earlier build put
    // there is dropped here, on the first launch of this one, so he does not
    // have to delete our sample numbers by hand. Settings stay his.
    if (session == 'account') {
      final Settings kept = data.settings;
      final String keptMonth = data.month;
      final List<Category> keptCats = data.categories;
      if (!any && !hasCache) {
        // Nothing was ever stored on this phone and the cache holds nothing
        // either: an account starts empty. With a cache, the rows above are
        // already what the last save projected, and they stay.
        data = emptyData();
        data.settings = kept;
      } else if (prefs.getString(kDemo) == '1') {
        // This blob is the seed we wrote, with anything on top of it. Nothing
        // is kept on the phone to fall back to, and nothing needs to be: his
        // rows are on his account, so a seeded blob is dropped here and the
        // line on the home screen says it happened.
        data = emptyData();
        data.settings = kept;
        data.month = keptMonth;
        if (keptCats.isNotEmpty) data.categories = keptCats;
        demoCleared = true;
      }
      usingDemoData = false;
    }
    // An account launch reads the account, not the disk. Whatever an earlier
    // build left on this phone is cleared here, once, and never written again:
    // the rows, the cache and the profile copy all come from the account now.
    // His name lives in its own key on the device; settings does not carry it,
    // so it is read here and put back into the data.
    final String? profileRaw = prefs.getString(kProfile);
    if (profileRaw != null && profileRaw.isNotEmpty) {
      try {
        final dynamic j = jsonDecode(profileRaw);
        if (j is Map<String, dynamic>) {
          _profileName = '${j['name'] ?? ''}';
          _profileNameEn = '${j['nameEn'] ?? ''}';
          _avatarKey = '${j['avatar'] ?? ''}';
        }
      } catch (_) {
        // A blob this build cannot read leaves the profile empty rather than
        // guessing at it.
      }
    }
    // The language he chose, applied before the first frame. `uiLang` started
    // at English and nothing ever set it from the stored setting, so every
    // launch put the app back into English while his choice sat in the data,
    // intact and unread - which is exactly what he saw: Arabic, close the app,
    // open it, English again. The setter carries the digit shape with it.
    uiLang = data.settings.lang;
    _applyProfile();
    await applyCurrencyDefault();
    accountToken = prefs.getString(kToken) ?? '';
    accountEmail = prefs.getString(kEmail) ?? '';
    // The picture store is on the owner's folder before any screen can read a
    // key out of the profile it just loaded.
    await _applyAttachmentScope();
    // A launch opens the account the phone was last signed in with, so that is
    // the address the guard compares against until a sign-in replaces it.
    addressBeforeSignIn = accountEmail.trim().toLowerCase();
    accountVerified = prefs.getBool(kVerified) ?? false;
    serverRev = prefs.getInt(kRev) ?? -1;
    // A missing token is not a decision to sign out. The session and the
    // identity stay, and the account panel asks for one sign-in instead of
    // presenting him as a stranger.
    // A session is the account now: the old server's token is gone, so there
    // is nothing that can fail to survive and nothing that needs a second
    // sign-in. The flag stays in the model because screens read it, and it is
    // always false.
    accountNeedsReauth = false;
    pendingEntries = <Entry>[];
    final String? pend = prefs.getString(kPending);
    if (pend != null && pend.isNotEmpty) {
      try {
        final dynamic list = jsonDecode(pend);
        if (list is List) {
          for (final dynamic e in list) {
            if (e is Map<String, dynamic>)
              pendingEntries.add(Entry.fromJson(e));
          }
        }
      } catch (_) {
        // A blob this build cannot read is dropped rather than guessed at.
      }
    }
    seedAutoBanks();
    openOnCurrentPeriod();
    loaded = true;
    notifyListeners();
  }

  /// Adds a category he typed himself. A name that already exists is not
  /// duplicated: the existing one comes back instead, because two categories
  /// with one name would split his history and break the suggestion.
  Future<Category?> addCategory(
    String name, {
    String parent = '',
    String icon = '',
  }) async {
    categoriesDirty = true;
    final String clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return null;
    // A new category always belongs somewhere in the tree: it is a
    // sub-category of the main one he picked.
    final String mainId = parent.isNotEmpty
        ? parent
        : (data.mainCategories.isEmpty ? '' : data.mainCategories.first.id);
    for (final Category c in data.categories) {
      if (c.group == mainId &&
          (c.en.trim().toLowerCase() == clean.toLowerCase() ||
              (c.ar.trim().isNotEmpty && c.ar.trim() == clean))) {
        return c;
      }
    }
    int next = 1;
    for (final Category c in data.categories) {
      final int n = int.tryParse(c.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (n >= next) next = n + 1;
    }
    final Category created = Category(
      id: 'u$next',
      en: clean,
      ar: clean,
      group: mainId,
      icon: icon.isNotEmpty ? icon : 'box',
    );
    data.categories.add(created);
    noteNewRow('categories', created.id);
    await persist();
    return created;
  }

  /// How many entries are filed under a category. The delete sheet shows this
  /// number before he confirms, so it is the count that will move.
  int entriesUsing(String categoryId) =>
      data.entries.where((Entry e) => e.categoryId == categoryId).length;

  /// Renames one category in place. Only the language he typed in changes, so a
  /// category that already had a name in both languages keeps its other side
  /// instead of being half-translated by a guess. Entries are untouched: they
  /// point at the id, which does not change.
  Future<bool> renameCategory(String id, String name, {bool ar = false}) async {
    final String clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return false;
    final int i = data.categories.indexWhere((Category c) => c.id == id);
    if (i < 0) return false;
    final Category c = data.categories[i];
    final String en = ar ? c.en : clean;
    final String arName = ar ? clean : c.ar;
    if (en == c.en && arName == c.ar) return true;
    data.categories[i] = c.copyWith(en: en, ar: arName);
    noteEdit('categories', id);
    await persist();
    return true;
  }

  /// Renames a category and sets the character it is drawn with, in one write.
  /// The emoji comes from his own keyboard, so it can be any character; only
  /// the first one is kept. An empty emoji clears it and the icon name returns.
  /// Both live on the category row as `en`/`ar` and `emoji`, so the document
  /// keeps the shape his categories already have.
  Future<bool> editCategory(
    String id, {
    required String name,
    required String emoji,
    bool ar = false,
    String? icon,
  }) async {
    categoriesDirty = true;
    final int i = data.categories.indexWhere((Category c) => c.id == id);
    if (i < 0) return false;
    final Category c = data.categories[i];
    final String clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final String en = ar ? c.en : (clean.isEmpty ? c.en : clean);
    final String arName = ar ? (clean.isEmpty ? c.ar : clean) : c.ar;
    final String one = emoji.trim().characters.isEmpty
        ? ''
        : emoji.trim().characters.take(1).toString();
    final String nextIcon = icon == null ? c.icon : icon.trim();
    if (en == c.en && arName == c.ar && one == c.emoji && nextIcon == c.icon) {
      return true;
    }
    data.categories[i] = Category(
      id: c.id,
      en: en,
      ar: arName,
      group: c.group,
      icon: nextIcon,
      emoji: one,
      pic: c.pic,
    );
    noteEdit('categories', id);
    await persist();
    return true;
  }

  /// Points a category at a picture in the attachment store, or clears it with
  /// an empty key. Only the key is written, so the document never grows by an
  /// image.
  Future<bool> setCategoryPicture(String id, String key) async {
    categoriesDirty = true;
    final int i = data.categories.indexWhere((Category c) => c.id == id);
    if (i < 0) return false;
    final Category c = data.categories[i];
    if (c.pic == key) return true;
    data.categories[i] = Category(
      id: c.id,
      en: c.en,
      ar: c.ar,
      group: c.group,
      icon: c.icon,
      emoji: c.emoji,
      pic: key,
    );
    noteEdit('categories', id);
    await persist();
    return true;
  }

  /// Moves a category into another group and/or to another place among its
  /// siblings. Entries keep pointing at the same id, so nothing he recorded
  /// changes; only the order and the group it is drawn under.
  Future<bool> moveCategory(String id, {String? group, int? index}) async {
    categoriesDirty = true;
    final int i = data.categories.indexWhere((Category c) => c.id == id);
    if (i < 0) return false;
    final Category c = data.categories[i];
    // A main category is a group heading, not a row he files into; moving it
    // would move every category under it.
    if (c.isMain) return false;
    final String toGroup = (group == null || group.isEmpty) ? c.group : group;
    final bool groupOk = data.categories.any(
      (Category d) =>
          d.isMain &&
          d.id == toGroup &&
          isIncomeId(d.id) == (isIncomeId(c.group) || isIncomeId(toGroup)),
    );
    if (!groupOk) return false;
    final List<Category> rest = <Category>[...data.categories]..removeAt(i);
    final List<int> slots = <int>[];
    for (int k = 0; k < rest.length; k++) {
      if (!rest[k].isMain && rest[k].group == toGroup) slots.add(k);
    }
    int at = index ?? slots.length;
    if (at < 0) at = 0;
    if (at > slots.length) at = slots.length;
    final int insertAt = at < slots.length
        ? slots[at]
        : (slots.isEmpty ? rest.length : slots.last + 1);
    rest.insert(insertAt, c.copyWith(group: toGroup));
    data.categories
      ..clear()
      ..addAll(rest);
    // The moved row, and the siblings whose place in the order it took.
    noteEdit('categories', id);
    for (final Category sibling in data.categories) {
      if (!sibling.isMain && sibling.group == toGroup && sibling.id != id) {
        noteEdit('categories', sibling.id);
      }
    }
    await persist();
    return true;
  }

  /// Deletes a category only when its entries have somewhere to go. Returns the
  /// number of entries that moved, or -1 when nothing was deleted: no
  /// destination, the same id, an unknown id, or a group heading (deleting one
  /// would orphan everything under it).
  Future<int> deleteCategory(String id, {required String into}) async {
    final int i = data.categories.indexWhere((Category c) => c.id == id);
    if (i < 0) return -1;
    final Category c = data.categories[i];
    _dropPicture(c.pic);
    if (c.isMain) return -1;
    // A destination is only needed when something would be left without a
    // category. Nothing to move means nothing to lose, so an unused category
    // deletes on its own.
    if (entriesUsing(id) > 0) {
      if (into.isEmpty || into == id) return -1;
      final bool destOk = data.categories.any(
        (Category d) =>
            d.id == into &&
            !d.isMain &&
            isIncomeId(d.id) == isIncomeId(c.id),
      );
      if (!destOk) return -1;
    }
    int moved = 0;
    for (int k = 0; k < data.entries.length; k++) {
      if (data.entries[k].categoryId != id) continue;
      data.entries[k] = data.entries[k].copyWith(categoryId: into);
      // Each moved entry goes up carrying its new category, before the
      // category it left is tombstoned.
      noteEdit('entries', data.entries[k].id);
      moved++;
    }
    // A budget follows the entries, otherwise the money would stay attached to
    // a category that no longer exists.
    final double budget = data.budgets[id] ?? 0;
    if (budget != 0) {
      noteRemoval('budgets', id);
      data.budgets[into] = (data.budgets[into] ?? 0) + budget;
      noteEdit('budgets', into);
    }
    data.budgets.remove(id);
    // Last: the category itself, after everything that pointed at it moved.
    noteRemoval('categories', id);
    data.categories.removeAt(i);
    removedCategories.add(id);
    categoriesDirty = true;
    await persist();
    return moved;
  }

  /// Deletes a category after he has named where every one of its entries
  /// goes. Nothing is written until every entry has a destination: a map that
  /// misses one, names the category itself, or names a group heading returns
  /// -1 and changes nothing, so backing out halfway leaves the ledger as it
  /// was. Returns how many entries moved.
  Future<int> reassignAndDelete(String id, Map<String, String> moves) async {
    categoriesDirty = true;
    final int i = data.categories.indexWhere((Category c) => c.id == id);
    if (i < 0) return -1;
    final Category c = data.categories[i];
    if (c.isMain) return -1;
    final List<Entry> using = data.entries
        .where((Entry e) => e.categoryId == id)
        .toList();
    for (final Entry e in using) {
      final String? to = moves[e.id];
      if (to == null || to.isEmpty || to == id) return -1;
      final bool ok = data.categories.any(
        (Category d) =>
            d.id == to && !d.isMain && isIncomeId(d.id) == isIncomeId(c.id),
      );
      if (!ok) return -1;
    }
    if (moves.keys.any((String k) => !using.any((Entry e) => e.id == k)))
      return -1;
    for (int k = 0; k < data.entries.length; k++) {
      final Entry e = data.entries[k];
      if (e.categoryId != id) continue;
      data.entries[k] = e.copyWith(categoryId: moves[e.id]!);
      noteEdit('entries', data.entries[k].id);
    }
    final double budget = data.budgets[id] ?? 0;
    if (budget != 0 && using.isNotEmpty) {
      final String first = moves[using.first.id]!;
      noteRemoval('budgets', id);
      data.budgets[first] = (data.budgets[first] ?? 0) + budget;
      noteEdit('budgets', first);
    }
    data.budgets.remove(id);
    // The category goes last, so no entry and no budget is ever left pointing
    // at a row the account has already been told to remove.
    noteRemoval('categories', id);
    data.categories.removeAt(i);
    removedCategories.add(id);
    await persist();
    return using.length;
  }

  /// Writes the categories, budgets and entries after a migration, so the move
  /// happens once rather than on every launch.
  Future<void> _persistCategories() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kCategories,
        jsonEncode(data.categories.map((Category c) => c.toJson()).toList()),
      );
      await prefs.setString(docKey(kBudgets), jsonEncode(data.budgets));
      await prefs.setString(
        kEntries,
        jsonEncode(data.entries.map((Entry e) => e.toJson()).toList()),
      );
    } catch (_) {
      // A failed write leaves the old blob in place; the next launch migrates
      // again, which is safe because the move is idempotent.
    }
  }

  /// Opens the app with nothing in it. No demo seed, and no key is written
  /// except the session, so a guest never sees numbers he did not type.

  /// The entries he made while trying the app as a guest, held in memory only
  /// while the one question about them is open. Guest mode is a trial, not a
  /// second store: nothing is copied anywhere until he says yes.

  /// Puts the one question: do you want the entries you made as a guest? It is
  /// asked once, and answered either way it never comes back.

  /// Yes: the guest entries are written into the account on this phone, once,
  /// without repeating anything already there. Returns how many landed.

  /// No, or a dismissal: the offer is dropped and the question is closed. What
  /// was typed as a guest is a trial and goes with it.

  /// True once he has dismissed the guest-entries banner. The entries stay on
  /// the phone and Settings still offers the same action, so dismissing is not
  /// a dead end.
  bool pendingDismissed = false;

  void dismissPending() {
    pendingDismissed = true;
    notifyListeners();
  }

  /// The held entries that name an account this ledger does not have. They are
  /// listed rather than guessed at, and stay held until he says where they go.
  List<Entry> get unattributedPending => pendingEntries
      .where(
        (Entry e) =>
            e.accountId.isNotEmpty &&
            !data.accounts.any((Account a) => a.id == e.accountId),
      )
      .toList();

  /// Moves the guest entries into the ledger on this phone. An entry already
  /// here (same day, amount, direction and merchant) is not written twice, and
  /// an entry whose account is missing is left held. Returns how many landed.
  Future<int> importPending() async {
    final List<Entry> keep = <Entry>[];
    int moved = 0;
    for (final Entry e in pendingEntries) {
      if (e.accountId.isNotEmpty &&
          !data.accounts.any((Account a) => a.id == e.accountId)) {
        keep.add(e);
        continue;
      }
      final bool there = data.entries.any(
        (Entry x) =>
            x.date == e.date &&
            x.type == e.type &&
            (x.amount - e.amount).abs() < 0.005 &&
            // The same money in a different currency is a different payment:
            // 60 pounds and 60 dollars on the same day at the same shop are
            // two rows, and dropping one loses money he spent.
            data.currencyOfAccount(x.accountId) ==
                data.currencyOfAccount(e.accountId) &&
            // And when both rows name an account, it has to be the same one:
            // the web app keys its own import on the account for this reason.
            // A row with no account yet is still matched by its money.
            (x.accountId.isEmpty ||
                e.accountId.isEmpty ||
                x.accountId == e.accountId) &&
            x.merchant.trim().toLowerCase() == e.merchant.trim().toLowerCase(),
      );
      if (there) continue;
      final Entry copy = Entry(
        id: nextEntryId(),
        date: e.date,
        amount: e.amount,
        type: e.type,
        categoryId: e.categoryId,
        accountId: e.accountId,
        toAccountId: e.toAccountId,
        merchant: e.merchant,
        description: e.description,
        month: e.month,
        time: e.time,
        billId: e.billId,
      );
      data.entries.add(copy);
      noteNewRow('entries', '${copy.id}');
      moved++;
    }
    pendingEntries = keep;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      kPending,
      jsonEncode(pendingEntries.map((Entry e) => e.toJson()).toList()),
    );
    if (pendingEntries.isEmpty) pendingDismissed = false;
    notifyListeners();
    await persist();
    return moved;
  }

  /// Opens the app as a trial: no account, no session, no server, and a
  /// document under [kTrialPrefix] that no signed-in launch ever reads.
  ///
  /// It opens empty on purpose. A trial that began on whatever document the
  /// device was holding would show one person's rows to the next, which is the
  /// exact accident this mode must not have.
  Future<void> startTrial() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    session = 'guest';
    await prefs.setString(kSession, session);
    data = emptyData();
    pendingEntries = <Entry>[];
    usingDemoData = false;
    demoCleared = false;
    databaseMode = false;
    saveFailed = false;
    localLocked = false;
    loaded = true;
    notifyListeners();
    await persist(wait: true);
  }

  /// Everything the trial wrote, deleted from this device. Only the trial's own
  /// namespace is touched: an account's keys are not read, not listed and not
  /// removed here.
  Future<void> deleteTrialData() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await discardTrialData();
    data = emptyData();
    pendingEntries = <Entry>[];
    pendingDismissed = false;
    usingDemoData = false;
    databaseMode = false;
    session = '';
    await prefs.setString(kSession, session);
    loaded = false;
    notifyListeners();
  }

  /// Set when the trial's own button asks for the sign-up form, so the gate
  /// opens on "create an account" rather than on the two ways in.
  bool openSignupNext = false;

  /// Leaves the trial for the sign-up form without throwing the trial away:
  /// the document stays under its prefix until the person answers the one
  /// question about it, and [deleteTrialData] is what finally removes it.
  Future<void> leaveTrialForSignup() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    openSignupNext = true;
    session = '';
    await prefs.setString(kSession, session);
    notifyListeners();
  }

  /// What the trial holds, read straight from its own keys without loading any
  /// of it into the session that is running now.
  Future<({int entries, int accounts, int bills})> trialSummary() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    int count(String key) {
      final String? raw = prefs.getString('$kTrialPrefix$key');
      if (raw == null || raw.isEmpty) return 0;
      try {
        final dynamic j = jsonDecode(raw);
        return j is List ? j.length : 0;
      } catch (_) {
        return 0;
      }
    }

    return (
      entries: count(kEntries),
      accounts: count(kAccounts),
      bills: count(kBills),
    );
  }

  /// Everything the trial wrote, deleted, with the session left exactly as it
  /// is. This is the "start clean" answer: the person is signed in now, and
  /// what they made in the trial goes, without signing them back out.
  Future<void> discardTrialData() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    for (final String k in prefs
        .getKeys()
        .where((String k) => k.startsWith(kTrialPrefix))
        .toList()) {
      await prefs.remove(k);
    }
    pendingEntries = <Entry>[];
    pendingDismissed = false;
    notifyListeners();
  }

  /// Reads the trial document into the account that was just created. It is
  /// only ever called on a brand-new account, which holds nothing of its own,
  /// so the trial becomes that account rather than being merged into it: both
  /// started from the same default categories, so the rows keep their ids and
  /// nothing has to be remapped. The trial keys go afterwards, in one pass, and
  /// only the trial keys.
  Future<bool> keepTrialInAccount() async {
    // The guard that matters more than the feature: this copies the trial over
    // the account it is called on, so it refuses to run on an account that
    // already holds anything. A real ledger is never overwritten by a trial.
    if (data.entries.isNotEmpty || data.accounts.isNotEmpty) return false;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? entriesRaw = prefs.getString('$kTrialPrefix$kEntries');
    if (entriesRaw == null) return false;
    Map<String, dynamic> read(String key) {
      final String? raw = prefs.getString('$kTrialPrefix$key');
      if (raw == null || raw.isEmpty) return <String, dynamic>{};
      try {
        final dynamic j = jsonDecode(raw);
        if (j is Map<String, dynamic>) return j;
        if (j is List) return <String, dynamic>{'rows': j};
      } catch (_) {
        // A trial blob this build cannot read keeps the account empty rather
        // than filling it with a guess.
      }
      return <String, dynamic>{};
    }

    final Map<String, dynamic> raw = <String, dynamic>{
      'settings': read(kSettings),
      'entries': jsonDecode(entriesRaw),
      'accounts': jsonDecode(prefs.getString('$kTrialPrefix$kAccounts') ?? '[]'),
      'categories':
          jsonDecode(prefs.getString('$kTrialPrefix$kCategories') ?? '[]'),
      'budgets': jsonDecode(prefs.getString('$kTrialPrefix$kBudgets') ?? '{}'),
      'goals': jsonDecode(prefs.getString('$kTrialPrefix$kGoals') ?? '[]'),
      'bills': jsonDecode(prefs.getString('$kTrialPrefix$kBills') ?? '[]'),
    };
    final MoneyData kept = fromPayload(raw);
    data.accounts = kept.accounts;
    data.entries = kept.entries;
    if (kept.categories.isNotEmpty) data.categories = kept.categories;
    data.budgets = kept.budgets;
    data.goals = kept.goals;
    data.bills = kept.bills;
    for (final String k in prefs
        .getKeys()
        .where((String k) => k.startsWith(kTrialPrefix))
        .toList()) {
      await prefs.remove(k);
    }
    notifyListeners();
    await persist(wait: true);
    return true;
  }

  /// Signing in when the app was not in guest mode.
  Future<void> enterAccount() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    session = 'account';
    await prefs.setString(kSession, session);
    notifyListeners();
  }

  /// Keeps the server's session on the device, so the next launch is signed in.
  Future<void> rememberSession() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(kToken, accountToken);
    await persistIdentity();
  }

  /// Re-reads the identity the session carries and repaints.
  ///
  /// A browser restores its session after the first frame, so the address and
  /// the profile row arrive later than the screen that shows them. Writing
  /// them without a notify is how the header drew initials and an empty email
  /// over a page that had already fetched the picture: the values were there,
  /// the widgets were never told.
  void refreshIdentity() {
    final String fromSession = supabaseUserEmail;
    bool changed = false;
    if (accountEmail.trim().isEmpty && fromSession.isNotEmpty) {
      accountEmail = fromSession;
      changed = true;
    }
    if (changed) unawaited(persistIdentity());
    notifyListeners();
    // The picture may have been waiting for the row rather than for the bytes:
    // ask now, and once more a moment later, which is the window a cold load
    // spends between the session and the profile row.
    unawaited(ensureAvatarBytes());
    Timer(const Duration(milliseconds: 1500), () {
      unawaited(ensureAvatarBytes());
    });
  }

  /// The address this session belongs to.
  ///
  /// The stored one is the phone's own record, written by the identity call.
  /// A browser signs in through Supabase directly and that call never runs
  /// there, so the session's own user is read when the record is empty -
  /// otherwise the Profile screen shows a name with no address under it.
  String get signedInEmail {
    if (accountEmail.trim().isNotEmpty) return accountEmail.trim();
    try {
      return supabaseUserEmail;
    } catch (_) {
      return '';
    }
  }

  /// Writes who this session belongs to, so a launch reads the same person
  /// back. Safe to call at any time: it only ever writes what is in memory.
  Future<void> persistIdentity() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (accountEmail.isEmpty) {
      await prefs.remove(kEmail);
    } else {
      await prefs.setString(kEmail, accountEmail);
    }
    await prefs.setBool(kVerified, accountVerified);
    accountNeedsReauth = session == 'account' && accountToken.isEmpty;
  }

  /// Forgets the session and returns to the gate.
  /// Asks the account to send a password reset to his address. The app has no
  /// endpoint that sets a password for a signed-in session, so this is the
  /// route that exists: the same one the sign-in screen's "forgot" uses.
  Future<String?> requestPasswordReset() async {
    final String email = accountEmail;
    if (email.isEmpty) return 'no account';
    if (databaseMode && supabaseAuthReady) {
      // The reset has to be asked of the server that holds the account. The old
      // server has never heard of these addresses, so its answer was a cheerful
      // "sent" for a mail that would never arrive: the one flow where a wrong
      // success is worse than an error, because he would sit waiting for it.
      final SignInResult r = await supabaseReset(email);
      final String msg = r.message ?? '';
      if (msg.isEmpty) return null;
      return r.unreachable || msg == 'offline'
          ? 'Could not reach the account.'
          : (uiLang == 'ar'
                ? 'مقدرتش أبعت لينك التغيير دلوقتي. جرّب تاني بعد شوية.'
                : 'Could not send the reset link right now. Try again in a moment.');
    }
    try {
      return await const MoneyApiClient().askReset(email);
    } catch (_) {
      return 'Could not reach the account.';
    }
  }

  Future<String?> signOut() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // A sign-out never takes unsent work with it. The outbox lives in the same
    // device cache the next account sets aside, so signing out with a write
    // still waiting is how a 500 EGP account disappeared: it was on the phone,
    // not on the server, and the switch cleared the phone.
    final Ledger? held = ledgerCache;
    final int waiting = held?.outbox.length ?? 0;
    if (waiting > 0) {
      return uiLang == 'ar'
          ? 'فيه $waiting تغيير لسه ما وصلش للسيرفر. سيب التطبيق يرفعهم الأول، أو دوس "جرّب تاني" في الإعدادات، وبعدها اخرج.'
          : '$waiting change(s) have not reached the server yet. Let the app send them first, or tap "Try again" in Settings, then sign out.';
    }
    // What happens to the ledger on this phone is decided here, not left to be
    // inherited: it stays, and it is marked as the account it came from, so a
    // different account signing in next sets it aside instead of taking it.
    if ((prefs.getString(kDocOwner) ?? '').isEmpty &&
        accountEmail.trim().isNotEmpty) {
      await prefs.setString(kDocOwner, accountEmail.trim().toLowerCase());
    }
    await prefs.remove(kToken);
    await prefs.remove(kSession);
    await prefs.remove(kEmail);
    await prefs.remove(kVerified);
    // The first-frame copy goes with the session: the next person on this
    // phone sees nothing of his, not even for one frame.
    await DisplayCache.clear(prefs);
    // Signing out of the database clears the mode with the session: the next
    // launch is a guest until someone signs in again.
    databaseMode = false;
    session = '';
    accountToken = '';
    accountEmail = '';
    accountVerified = false;
    accountNeedsReauth = false;
    // The document on this phone is still his, so its pictures stay readable
    // to him after a sign-out; the next account that signs in is what moves
    // the store to another folder.
    await _applyAttachmentScope();
    notifyListeners();
    return null;
  }

  Future<void> persist({bool wait = false}) async {
    bool landed = true;
    try {
      await _persist();
    } catch (_) {
      landed = false;
    }
    if (landed) {
      if (saveFailed) await _clearSaveFailedMark();
      saveFailed = false;
      saveFailedAt = null;
    } else {
      saveFailed = true;
      saveFailedAt = DateTime.now();
      await _writeSaveFailedMark();
    }
    notifyListeners();
    if (databaseMode) {
      // A save on the account is a write to the account: the profile's
      // columns, then a picture whose row has an id at last, then the rows.
      //
      // The default is the background write: the row is on the phone and on
      // the screen before this returns, and the account gets it behind the
      // screen. Eight tables and a profile row pulled and pushed on the frame
      // he tapped save was a second of nothing happening, and he read it as the
      // app being slow to record a coffee. `wait: true` is for the two callers
      // that have nothing on screen to update until the answer arrives.
      if (!wait) {
        _afterSave = _pushAfterSave();
        unawaited(_afterSave!);
        return;
      }
      await _pushProfile();
      // The row goes first. A picture that is slow to upload used to stand in
      // front of it, and an entry with a photo on a weak connection stayed on
      // the phone while the file crawled - which read as "it did not save".
      // The row now goes up without a picture, and the pass below patches the
      // path in once the bytes are on the account.
      await _syncEngine();
      if (_picturesInFlight == null) await _sendLocalPictures();
      return;
    }
    _schedulePush();
  }

  /// Ask the phone to write its copy again, and the account after it.
  ///
  /// This is what the banner's one button calls. It is a whole save, not a
  /// special path: the same code that failed is the code that has to succeed.
  Future<void> retrySave() => persist(wait: true);

  /// The mark a failed write leaves on the phone, so the next launch says it
  /// rather than opening on a copy that is missing the rows.
  ///
  /// Best effort on purpose: the write that just failed was very likely this
  /// same storage, so a mark that cannot be written is not a second failure to
  /// report. The flag in memory still drives the banner for this run.
  Future<void> _writeSaveFailedMark() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(kSaveFailed, DateTime.now().toIso8601String());
    } catch (_) {
      // Nothing more to do: the banner is already up for this run.
    }
  }

  Future<void> _clearSaveFailedMark() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(kSaveFailed);
    } catch (_) {
      // A mark that cannot be cleared is corrected on the next save.
    }
  }

  /// The write that follows a save, after the screen has already moved on.
  /// Held so a test (and a second save) can wait for the answer instead of
  /// guessing how long it takes.
  Future<void>? _afterSave;
  Future<void>? get afterSave => _afterSave;

  /// The write that follows a movement, after the screen has already moved on.
  ///
  /// One insert, then the account's own answer. A row the account refused is
  /// not a row that will go up later, so it comes off the list and the toast
  /// carries the database's sentence; a row that could not be reached stays
  /// queued and goes up when the network is back.
  /// How many rows the last save took off the list because the account refused
  /// them.
  ///
  /// The dialog that opens over a write reads this. It used to count the rows
  /// it had just put in memory and say "Added 10 entries" over ten rows the
  /// account never took: the count has to be the ledger's, and this is the only
  /// place that knows what the account said.
  int lastRefusedRows = 0;

  Future<void> _pushAfterSave() async {
    lastRefusedRows = 0;
    await _pushProfile();
    // One insert, and no month pulled behind it. The row goes before the
    // picture for the reason in persist(): a slow file must not hold the entry.
    await _syncEngine(pull: false);
    if (_picturesInFlight == null) await _sendLocalPictures();
    final SyncEngine? e = engine;
    if (e == null || offline) return;
    final List<SyncOp> parked = <SyncOp>[
      for (final SyncOp op in e.ledger.outbox)
        if (op.parked && (op.table == 'entries' || op.table == 'accounts'))
          op,
    ];
    if (parked.isEmpty) return;
    // A refused row stays on the list, marked, with the account's own sentence.
    // Taking it off is how ten imported rows and a 4,004 transfer were written,
    // refused, and then disappeared while the dialog over them still said they
    // were added: the ledger looked untouched and the money was at the bank.
    // The row is not saved - it says so, and nothing pushes it as saved - but
    // it is his row and it does not leave the screen behind his back.
    final Set<String> refusedIds = <String>{
      for (final SyncOp op in parked) op.rowId,
    };
    refusedRows.removeWhere((String id) => !refusedIds.contains(uuidOf(id)));
    refusedAccounts.removeWhere((String id) => !refusedIds.contains(uuidOf(id)));
    for (final SyncOp op in parked) {
      if (op.table == 'entries') {
        final int i = data.entries.indexWhere(
          (Entry en) => uuidOf(en.id) == op.rowId,
        );
        if (i >= 0) {
          refusedRows.add(data.entries[i].id);
          lastRefusedRows++;
        }
      } else if (op.table == 'accounts') {
        final int i = data.accounts.indexWhere(
          (Account a) => uuidOf(a.id) == op.rowId,
        );
        if (i >= 0) {
          refusedAccounts.add(data.accounts[i].id);
          lastRefusedRows++;
        }
      }
    }
    notifyListeners();
    _clearSettledRefusals();
    await _persist();
  }

  /// A save on a signed-in phone goes to the account too, shortly after the
  /// typing stops, so what he enters is on the server without him asking. It is
  /// fire-and-forget on purpose: a slow network must never hold up the screen,
  /// and a failed push is retried by the next save or the next sign-in.
  Timer? _pushTimer;
  String lastSyncError = '';

  /// Why the profile's own columns were refused. Kept apart from the rows on
  /// purpose: a refused profile write used to make an account save report
  /// failure, which sent the search after the wrong table.
  String profileError = '';

  /// True from the moment an account launch starts until the first answer from
  /// the server arrives. No screen draws an empty state while it is true: a
  /// list that is empty because it has not been read yet says "you have
  /// nothing", which is a lie about his data.
  bool accountLoading = false;

  /// Why the last account read did not finish. Empty when it did, or when
  /// nothing has been read yet. A screen shows this with a retry, never as an
  /// empty state.
  String accountLoadError = '';

  /// Why the store refused the last row it was handed, in words a screen can
  /// print.
  ///
  /// A toast is drawn by the shell, so a refusal that happens while a page is
  /// open over it - the entry page, for one - was written where nobody could
  /// see it: he tapped save, nothing happened, and nothing said why. The
  /// sentence lives here as well, so the page that asked can show it.
  String lastRefusal = '';

  /// The server's own words for the last write it refused, in the order they
  /// came. It is on the store so a screen can show it: a refusal that is only
  /// written to a list nobody reads is how a row sat on the phone saying "not
  /// on the server yet" with no reason and no end.
  String syncNotice = '';

  /// How many of the waiting writes the server has refused. They are still in
  /// the outbox, so nothing is lost, and retryParked() asks again.
  int get refusedWrites {
    final Ledger? l = ledgerCache;
    if (usingDemoData || l == null) return 0;
    return l.outbox.where((SyncOp o) => o.parked).length;
  }

  /// The row a parked operation should send now, built from the ledger rather
  /// than from the copy it was first refused with.
  ///
  /// A refused row's payload was built by the build that wrote it. When the
  /// build was the thing at fault - every automation row carried a `source` the
  /// table does not allow - asking again with the same bytes asks the same
  /// question and gets the same refusal. The row in the ledger is the truth.
  Row? _rowForOp(SyncOp op) {
    switch (op.table) {
      case 'entries':
        for (final Entry e in data.entries) {
          if (uuidOf(e.id) == op.rowId) return entryRow(e);
        }
      case 'installments':
        for (final Installment p in data.installments) {
          if (uuidOf(p.id) == op.rowId) return installmentRow(p);
        }
      case 'installment_payments':
        for (final Installment p in data.installments) {
          for (final InstallmentPayment pay in p.schedule) {
            if ('${uuidOf(p.id)}|${pay.month}' == op.rowId) {
              return installmentPaymentRow(
                planId: p.id,
                payment: pay,
                dueOn: pay.date,
                paid: p.paidMonths.contains(pay.month),
              );
            }
          }
        }
      case 'accounts':
        for (final Account a in data.accounts) {
          if (uuidOf(a.id) == op.rowId) return accountRow(a);
        }
    }
    return null;
  }

  /// A copy of a row with a new kind and category, everything else untouched.
  Entry _withKind(Entry e, String type, String categoryId) => Entry(
    id: e.id,
    date: e.date,
    amount: e.amount,
    type: type,
    categoryId: categoryId,
    accountId: e.accountId,
    toAccountId: type == 'xfer' ? e.toAccountId : '',
    merchant: e.merchant,
    description: e.description,
    month: e.month,
    time: e.time,
    tags: e.tags,
    billId: e.billId,
    source: e.source,
    pic: e.pic,
  );

  /// Re-files the rows the automation wrote with a decision this build no
  /// longer makes.
  ///
  /// Two of them, both from the build that called every IPN a transfer: a row
  /// written as a transfer with no account at the other end (which the table
  /// refuses outright), and money spent filed under the Transfer category
  /// (which made the word "Transfer" sit over an expense on every screen). The
  /// decision is made in one place, so it is made again here, for the rows it
  /// was wrong about - and only for rows the automation wrote.
  Future<int> refileAutomationRows() async {
    int changed = 0;
    for (int i = 0; i < data.entries.length; i++) {
      final Entry e = data.entries[i];
      if (!e.source.startsWith('sms')) continue;
      final bool dangling = e.type == 'xfer' && e.toAccountId.isEmpty;
      if (!dangling) continue;
      final String category = smsCategoryFor(
        e.merchant,
        transfer: false,
        income: false,
        text: e.description,
      );
      data.entries[i] = _withKind(
        e,
        'out',
        category.isEmpty ? e.categoryId : category,
      );
      noteEdit('entries', e.id);
      changed++;
    }
    if (changed > 0) {
      notifyListeners();
      await persist();
    }
    return changed;
  }

  /// Replaces a parked operation's payload with the row as it stands, and
  /// returns how many were rebuilt.
  int refreshParkedRows() {
    final Ledger? l = ledgerCache;
    if (l == null) return 0;
    int changed = 0;
    for (int i = 0; i < l.outbox.length; i++) {
      final SyncOp op = l.outbox[i];
      if (!op.parked || op.kind != TableOp.insert) continue;
      final Row? fresh = _rowForOp(op);
      if (fresh == null) continue;
      bool same = fresh.length == op.row.length;
      if (same) {
        for (final String k in fresh.keys) {
          if ('${fresh[k]}' != '${op.row[k]}') {
            same = false;
            break;
          }
        }
      }
      if (same) continue;
      l.outbox[i] = SyncOp(
        id: op.id,
        table: op.table,
        kind: op.kind,
        row: fresh,
        match: op.match,
        onConflict: op.onConflict,
      );
      changed++;
    }
    return changed;
  }

  /// Ask again for the writes the server refused, after he has seen why.
  Future<void> retryParked() async {
    final Ledger? l = ledgerCache;
    if (l == null) return;
    refreshParkedRows();
    for (final SyncOp op in l.outbox) {
      op.parked = false;
      op.nextAttempt = null;
    }
    syncNotice = '';
    await _syncEngine();
    _clearSettledRefusals();
    notifyListeners();
  }

  /// A row that is no longer refused is no longer marked. Called after every
  /// push that could have taken one.
  void _clearSettledRefusals() {
    final Ledger? l = ledgerCache;
    if (l == null) return;
    final Set<String> still = <String>{
      for (final SyncOp op in l.outbox)
        if (op.parked) op.rowId,
    };
    refusedRows.removeWhere((String id) => !still.contains(uuidOf(id)));
    refusedAccounts.removeWhere((String id) => !still.contains(uuidOf(id)));
  }

  /// Entries whose write is still in the outbox: on the phone, not yet taken by
  /// the server. A row that reads as saved before this clears is a row the app
  /// is lying about.
  bool entryPending(String id) {
    final Ledger? l = ledgerCache;
    if (usingDemoData || l == null) return false;
    return l.outbox.any(
      (SyncOp o) => !o.parked && o.table == 'entries' && o.rowId == id,
    );
  }

  /// Review only: the seed with nothing in the month he is looking at - a
  /// signed-in account that has not logged anything yet. Never a normal launch.
  void reviewEmptyMonth() {
    data.entries.removeWhere((Entry e) => e.month == data.month);
    notifyListeners();
  }

  /// Review only: the true first run - no accounts, no entries, no goals, no
  /// bills, no budgets - while still signed in.
  void reviewEmptyAll() {
    data.accounts.clear();
    data.entries.clear();
    data.goals.clear();
    data.bills.clear();
    data.budgets.clear();
    notifyListeners();
  }

  /// Review only: put one row in the outbox so the pending state can be seen
  /// without a server that refuses writes. Never called by a normal launch.
  void reviewQueueOne() {
    final Ledger l = ledgerCache ?? Ledger();
    ledgerCache = l;
    final String id = data.entries.isEmpty ? 'review-1' : data.entries.first.id;
    l.outbox.add(
      SyncOp(
        id: 'review-op',
        table: 'entries',
        kind: TableOp.insert,
        row: <String, dynamic>{'id': id},
        match: <String, dynamic>{'id': id},
      ),
    );
    notifyListeners();
  }

  /// True when this phone already holds rows to draw.
  ///
  /// What decides whether the app opens on a shape: a phone with his accounts
  /// and movements on it opens on them, and a device with nothing to show is
  /// the only one that waits.
  bool get hasLocalRows =>
      data.accounts.isNotEmpty ||
      data.entries.isNotEmpty ||
      data.categories.isNotEmpty ||
      data.bills.isNotEmpty ||
      data.goals.isNotEmpty;

  /// True while a row is on the phone and not yet on the account.
  ///
  /// The row is drawn at once and carries this: the list says "going up" in the
  /// row itself, without a sheet, an overlay or a spinner over the screen. A
  /// refused row is not uploading any more - it is gone from the list and the
  /// toast carries the reason.
  bool rowUploading(String table, String id) {
    final Ledger? l = ledgerCache;
    if (!databaseMode || l == null || usingDemoData) return false;
    final String key = uuidOf(id);
    for (final SyncOp op in l.outbox) {
      if (op.table == table && op.rowId == key) return true;
    }
    return false;
  }

  /// Rows the account refused. They stay on the list, marked, and the sentence
  /// the account gave is on [syncNotice] for the screen to print.
  final Set<String> refusedRows = <String>{};
  final Set<String> refusedAccounts = <String>{};

  /// True when the account refused this row. The row is still in the ledger.
  bool rowRefused(String table, String id) => table == 'accounts'
      ? refusedAccounts.contains(id)
      : refusedRows.contains(id);

  /// How many writes are waiting in all.
  /// True when the last sync could not reach the account at all. It is what
  /// tells "no network" apart from "the server refused something", so the line
  /// on the screen is the true one.
  bool offline = false;

  int get pendingWrites {
    final Ledger? l = ledgerCache;
    if (usingDemoData || l == null) return 0;
    return l.outbox.where((SyncOp o) => !o.parked).length;
  }

  /// Push what is waiting, now, and say whether the server took it.
  Future<bool> pushNow() async {
    if (!databaseMode || engine == null || usingDemoData) return true;
    await _syncEngine();
    // A row still in the outbox is a row the account does not have. Reporting
    // that as saved is how his account disappeared at the next launch: it was
    // on the phone, never on the server, and nothing said so.
    final bool waiting = engine!.ledger.outbox.isNotEmpty;
    return lastSyncError.isEmpty && !waiting;
  }

  /// His name, as typed here. Read back at launch and after every account
  /// read, so nothing the server returns can empty it.
  String _profileName = '';

  /// The same name in English, kept beside the Arabic one. Either can be empty;
  /// the screens take the one that matches the language, then the other.
  String _profileNameEn = '';

  /// The columns the account's profile row has, as the last read found them.
  ///
  /// A column the project does not have yet is never written: a save that
  /// fails on a missing column would show him an error about a database he
  /// cannot fix from the app. Empty until the row has been read once.
  Set<String> _profileColumns = <String>{};

  /// The profile row as the account last handed it over, so a column whose
  /// value did not change is not written back and a value this phone never saw
  /// is never cleared by an empty one.
  Row _profileLastRow = <String, dynamic>{};

  /// Test seams for the account's own profile row: read it, and write the
  /// columns that changed. A real build goes to the account.
  static Future<Row?> Function()? readProfileOverride;
  static Future<void> Function(Row patch)? saveProfileOverride;

  /// Reads the account's own profile row and applies it: both names, the phone,
  /// the picture's key, and the settings that are columns on the same row.
  ///
  /// The server is the truth for the account, so a value it holds wins over the
  /// device's. A column it holds nothing for keeps what the phone has, and what
  /// the phone has is then written up: an account that never received his name
  /// does not lose it, and does not stay without it either.
  Future<void> pullProfile() async {
    if (!databaseMode) return;
    final Future<Row?> Function()? stand = readProfileOverride;
    final Row? row = stand != null ? await stand() : await readAccountProfile();
    if (row == null || row.isEmpty) return;
    _profileColumns = row.keys.toSet();
    _profileLastRow = row;
    final Settings mine = data.settings;
    Settings after = settingsFromProfile(row, fallback: mine);
    // A setting this phone changed from its default is his choice here and it
    // stays. Pulling the account's older value over it is how his language
    // flipped back to English on the first sign-in of a new build; a phone that
    // never chose takes the account's value instead.
    after = after.copyWith(
      lang: mine.lang != _settingsDefault.lang ? mine.lang : after.lang,
      country: mine.country != _settingsDefault.country
          ? mine.country
          : after.country,
      currency: mine.currency != _settingsDefault.currency
          ? mine.currency
          : after.currency,
      theme: mine.theme != _settingsDefault.theme ? mine.theme : after.theme,
      accent: mine.accent != _settingsDefault.accent
          ? mine.accent
          : after.accent,
      monthStart: mine.monthStart != _settingsDefault.monthStart
          ? mine.monthStart
          : after.monthStart,
    );
    // The automation rules live on the row too, as one object.
    final Object? automation = row['automation_config'];
    if (automation is Map && automation.isNotEmpty) {
      try {
        final Object? a = automation['auto'];
        final Object? m = automation['sms'];
        if (a is Map) auto = AutoBook.fromJson(Map<String, dynamic>.from(a));
        if (m is Map) {
          sms = SmsLedger()..load(Map<String, dynamic>.from(m));
        }
      } catch (_) {
        // A shape this build cannot read leaves the rules as they are.
      }
    }
    _profileName = after.name;
    _profileNameEn = after.nameEn;
    // A key the account holds that this phone has no bytes for draws his
    // initials, which is honest. An empty column never throws away the picture
    // this phone holds.
    final String avatar = after.avatar.trim();
    if (avatar.isNotEmpty) _avatarKey = avatar;
    final int wasStart = data.settings.monthStart;
    data.settings = after.copyWith(avatar: _avatarKey);
    // A start day that just arrived from the account moves the period with it:
    // the month on screen was derived from the old one.
    if (data.settings.monthStart != wasStart) openOnCurrentPeriod();
    // The account's settings arrive after the first frame. Which language wins
    // was decided just above - the phone's choice if he made one, the account's
    // otherwise - and this makes the interface follow that decision instead of
    // staying on whatever the first frame drew.
    if (!settingsChanged.contains('lang') && uiLang != data.settings.lang) {
      uiLang = data.settings.lang;
    }
    _applyProfile();
    // The picture itself: the account holds the path, the phone holds a copy.
    // A phone that has never held this one draws his initials for now and gets
    // the real thing as soon as the download lands.
    unawaited(ensureAvatarBytes());
    // What this phone holds and the account does not goes up, so the next
    // sign-in - on this phone or another - has it.
    for (final MapEntry<String, String> e in kProfileColumnOf.entries) {
      if (!_profileColumns.contains(e.value)) continue;
      final Object? mineValue = _profileColumnValue(e.key);
      final String text = mineValue == null ? '' : '$mineValue'.trim();
      if (text.isEmpty) continue;
      if (coerce.text(row[e.value]).trim() == text) continue;
      // A setting counts as the phone's only when he chose it here; a default
      // is what a phone that never chose holds, and the account's value is
      // better than a default.
      if (_settingsColumns.contains(e.key) &&
          text == _settingDefaultOf(e.key)) {
        continue;
      }
      settingsChanged.add(e.key);
    }
    await persist();
    notifyListeners();
  }

  /// The columns that are settings rather than his own details.
  static const Set<String> _settingsColumns = <String>{
    'lang',
    'country',
    'cur',
    'theme',
    'accent',
    'monthStart',
  };

  static final Settings _settingsDefault = Settings();

  /// What a phone that never chose holds for one setting column.
  String _settingDefaultOf(String key) {
    switch (key) {
      case 'lang':
        return _settingsDefault.lang;
      case 'country':
        return _settingsDefault.country;
      case 'cur':
        return _settingsDefault.currency;
      case 'theme':
        return _settingsDefault.theme;
      case 'accent':
        return _settingsDefault.accent;
      case 'monthStart':
        return '${_settingsDefault.monthStart}';
      default:
        return '';
    }
  }

  /// Sends the pictures the phone still holds as keys, now rather than on the
  /// next save. The app never calls it; a test does.
  Future<void> sendLocalPicturesNow() => _sendLocalPictures();

  /// Sends every picture the phone still holds as a key, now that its row has
  /// an id to name it by.
  ///
  /// A picture is picked before its row exists, so the row cannot be written
  /// with a path at that moment: it carries the phone's key until this runs.
  /// One pass over the three tables that carry a picture, and each field
  /// becomes the path on the account. It converges: a field that already holds
  /// a path is left alone, and a run that fails changes nothing.
  Future<void> _sendLocalPictures() {
    if (!databaseMode) return Future<void>.value();
    // One pass at a time: a save that lands while a picture is still uploading
    // joins the pass that is running instead of starting a second one.
    final Future<void>? running = _picturesInFlight;
    if (running != null) return running;
    final Future<void> pass = _sendLocalPicturesPass().whenComplete(() {
      _picturesInFlight = null;
    });
    _picturesInFlight = pass;
    return pass;
  }

  Future<void>? _picturesInFlight;

  Future<void> _sendLocalPicturesPass() async {
    try {
      for (final Entry e in List<Entry>.of(data.entries)) {
        if (e.pic.isEmpty || isAccountPath(e.pic)) continue;
        final String path = picturePathOf('entries', e.id);
        if (path.isEmpty) continue;
        final String? done = await _sendOne(e.pic, path);
        if (done != null) {
          await upsertEntry(e.copyWith(pic: done));
          // The phone's copy has done its job: the bytes are in memory for the
          // rows on screen, and the file goes.
          await deletePicture(e.pic);
        }
      }
      for (final Account a in List<Account>.of(data.accounts)) {
        if (a.pic.isEmpty || isAccountPath(a.pic)) continue;
        final String path = picturePathOf('accounts', a.id);
        if (path.isEmpty) continue;
        final String? done = await _sendOne(a.pic, path);
        if (done != null) {
          await deletePicture(a.pic);
          await saveAccount(
            Account(
              id: a.id,
              name: a.name,
              opening: a.opening,
              kind: a.kind,
              icon: a.icon,
              currency: a.currency,
              limit: a.limit,
              graceDays: a.graceDays,
              keys: a.keys,
              pic: done,
            ),
          );
        }
      }
      for (final Category c in List<Category>.of(data.categories)) {
        if (c.pic.isEmpty || isAccountPath(c.pic)) continue;
        final String path = picturePathOf('categories', c.id);
        if (path.isEmpty) continue;
        final String? done = await _sendOne(c.pic, path);
        if (done != null) {
          await setCategoryPicture(c.id, done);
          await deletePicture(c.pic);
        }
      }
    } catch (_) {
      // Offline or refused: nothing is rewritten, and the next save asks again.
    }
  }

  /// One picture: the bytes from the phone's copy, to the account. Null when
  /// there is nothing to send or the account refused it.
  Future<String?> _sendOne(String localKey, String path) async {
    final Uint8List? bytes = await readPicture(localKey);
    if (bytes == null || bytes.isEmpty) return null;
    try {
      // A file that never finishes must not hold the pass or the next save:
      // after this the phone's copy stays where it is and the next save asks
      // again.
      final String done = await uploadPictureAt(
        path,
        bytes,
      ).timeout(const Duration(seconds: 20));
      rememberPicture(done, bytes);
      return done;
    } catch (e) {
      lastSyncError = pictureRefusal(e).isEmpty
          ? 'A picture did not reach the account.'
          : pictureRefusal(e);
      return null;
    }
  }

  /// Removes a row's picture from the account when the row goes. A picture
  /// nobody points at is a file that would sit in the bucket for ever.
  void _dropPicture(String field) {
    if (field.isEmpty || !isAccountPath(field)) return;
    unawaited(deletePictureAt(field));
  }

  /// Makes sure the phone holds the picture the account points at.
  ///
  /// The account's `avatar_path` is a file in Storage, not a link, so the bytes
  /// have to be fetched with the session. They are then written into the
  /// account's own folder under a key made from the path, which is what every
  /// circle on the screen reads - so the download happens once per device, and
  /// a phone that never held the picture gets it instead of his initials.
  Future<void> ensureAvatarBytes() async {
    final String path = data.settings.avatar.trim();
    if (path.isEmpty || !databaseMode) return;
    if (cachedPicture(path) != null) {
      // Already in memory from this session's draw.
      _avatarKey = path;
      return;
    }
    final Uint8List? bytes = await downloadAvatar(path);
    if (bytes == null || bytes.isEmpty) {
      // Still his initials on screen; the next launch and the next sync ask
      // again, and nothing is written that would claim the picture is here.
      _avatarRetry?.cancel();
      _avatarRetry = Timer(const Duration(seconds: 30), () {
        unawaited(ensureAvatarBytes());
      });
      return;
    }
    rememberPicture(path, bytes);
    _avatarKey = path;
    notifyListeners();
  }

  Timer? _avatarRetry;

  /// The value this phone would write into one profile column.
  Object? _profileColumnValue(String key) {
    switch (key) {
      case 'name':
        return _profileName;
      case 'nameEn':
        return _profileNameEn;
      case 'avatar':
        // The account's column is the path in Storage; the phone's own copy is
        // the key, and it never leaves the device.
        return data.settings.avatar;
      case 'lang':
        return data.settings.lang;
      case 'country':
        return data.settings.country;
      case 'cur':
        return data.settings.currency;
      case 'theme':
        return data.settings.theme;
      case 'accent':
        return data.settings.accent;
      case 'monthStart':
        return data.settings.monthStart;
      case 'automation':
        return <String, dynamic>{'auto': auto.toJson(), 'sms': sms.toJson()};
      default:
        return null;
    }
  }

  /// The columns to write for the settings he changed here, and only those.
  Row _profilePatch() {
    final Row row = <String, dynamic>{};
    // Until the row has been read once nothing is written: a column this app
    // guessed at is a refusal it cannot explain, and an empty value written
    // over one it never saw is a field he lost.
    if (_profileColumns.isEmpty) return row;
    for (final String key in settingsChanged) {
      final String column = kProfileColumnOf[key] ?? '';
      if (column.isEmpty) continue;
      // A column the row does not carry is not written.
      if (!_profileColumns.contains(column)) continue;
      final Object? mine = _profileColumnValue(key);
      if ('${mine ?? ''}'.trim() ==
          coerce.text(_profileLastRow[column]).trim()) {
        continue;
      }
      row[column] = mine;
      // The flag says the currency is his choice rather than the country's
      // default, so it travels with the currency it belongs to.
      if (key == 'cur') row['currency_chosen'] = true;
    }
    return row;
  }

  /// Sends the profile columns now rather than after the typing pause. The app
  /// never calls it; a test does, so it does not wait a second to see what went
  /// out.
  Future<bool> pushProfileNow() => _pushProfile();

  /// Sends the profile columns he changed to the account's own row.
  ///
  /// A refusal is shown in the database's words and is not retried; anything
  /// else stays changed and goes out with the next save, so a phone with no
  /// signal loses nothing.
  Future<bool> _pushProfile() async {
    if (!databaseMode || settingsChanged.isEmpty) return true;
    if (_profileColumns.isEmpty) {
      // The row has not been read on this launch, so what it carries is
      // unknown. Read it, then write: a change dropped because the schema was
      // not known yet is a field he typed and lost without a word.
      await pullProfile();
      if (_profileColumns.isEmpty) {
        profileError =
            'The account profile could not be read, so nothing was written.';
        notifyListeners();
        return false;
      }
    }
    // A picture he picked that never reached the account is sent now, from the
    // copy this phone holds: the bytes are the one thing a later save cannot
    // reconstruct.
    if (settingsChanged.contains('avatar') &&
        data.settings.avatar.isEmpty &&
        _avatarKey.isNotEmpty) {
      try {
        final Uint8List? bytes = await readPicture(_avatarKey);
        if (bytes != null && bytes.isNotEmpty) {
          data.settings = data.settings.copyWith(
            avatar: await uploadAvatar(bytes),
          );
        }
      } catch (_) {
        // Still not sent: it stays changed and the next save tries again.
      }
    }
    final Row patch = _profilePatch();
    if (patch.isEmpty) return true;
    final Set<String> sending = <String>{
      for (final String key in settingsChanged)
        if (kProfileColumnOf.containsKey(key) &&
            patch.containsKey(kProfileColumnOf[key]))
          key,
    };
    try {
      final Future<void> Function(Row)? stand = saveProfileOverride;
      if (stand != null) {
        await stand(patch);
      } else {
        await saveAccountProfile(patch);
      }
      settingsChanged.removeAll(sending);
      profileError = '';
      return true;
    } on RemoteRejected catch (e) {
      // The account answered and did not keep it. A retry will not help, so the
      // change leaves the queue and the sentence is kept for the screen that
      // asked.
      profileError = e.message;
      // No toast: a toast is cut off mid-sentence and sits behind the sheet
      // that asked. The screen that saved shows this in the refusal popup.
      settingsChanged.removeAll(sending);
      notifyListeners();
      return false;
    } on RemoteUnavailable catch (e) {
      // No answer at all: the columns stay changed, and the next save asks
      // again. Nothing is said here - the screen that is waiting gets the
      // reason from its own call.
      profileError = e.message;
      return false;
    } catch (_) {
      profileError = 'The profile did not reach the account.';
      return false;
    }
  }

  /// The avatar's key in the attachment store. Empty when he has not set one,
  /// in which case every circle draws his initials instead.
  String _avatarKey = '';
  String get avatarKey => _avatarKey;

  /// Points the avatar at a stored picture, or clears it with an empty key.
  /// Only the key is written, so the ledger never carries an image.
  Future<void> setAvatar(String key, {String remote = ''}) async {
    final bool pathChanged = remote != data.settings.avatar;
    if (_avatarKey == key && !pathChanged) return;
    _avatarKey = key;
    if (pathChanged) data.settings = data.settings.copyWith(avatar: remote);
    // Always a change to send, even when only the phone's copy moved: a picture
    // whose upload failed has no path yet, and this is what makes the next save
    // send it instead of leaving it on the device for good.
    settingsChanged.add('avatar');
    await persist();
    notifyListeners();
  }

  /// Puts the device's own name back into settings. Called after
  /// every payload is parsed into the data, and from the launch read.
  void applyDeviceProfile() => _applyProfile();

  void _applyProfile() {
    data.settings = data.settings.copyWith(
      name: _profileName,
      nameEn: _profileNameEn,
    );
  }

  /// Where the background write stands. Nothing draws a spinner from this on
  /// every save; the screens use it to say when they last matched the server.
  SyncState sync = SyncState.idle;

  /// When a write last succeeded. Null until the first one does, so "never"
  /// is a state the screen can say out loud instead of showing a fake time.
  DateTime? lastSyncedAt;

  Future<void>? _inFlight;
  bool _pushAgain = false;

  /// Test seam: the network write. A real build leaves it null and uses the
  /// account.
  static Future<String?> Function()? pushOverride;

  /// Test seam for the pull. A real build leaves it null and reads the account.
  static Future<String?> Function()? refreshOverride;

  /// Settings he changed on this device since the account was last read. Only
  /// these may differ from the account's own values; every other setting
  /// belongs to the account, so a phone that started from defaults cannot
  /// rewrite his period or his name.
  final Set<String> settingsChanged = <String>{};

  /// Rows he deleted on this device since the account was last written. A
  /// deletion he made is allowed to leave the account; a row that simply is not
  /// here any more is not. Without this the write guard would block his own
  /// deletes, which would be worse than the bug it fixes.
  final Map<String, Set<String>> removedRows = <String, Set<String>>{};

  /// Categories he deleted on this device and the account has not been told
  /// about yet. Carried as its own list, because the merge keeps the account's
  /// categories as the base and would otherwise bring a deleted one back.
  final Set<String> removedCategories = <String>{};

  /// Rows he made on this device since the account was last written. Only these
  /// are additions the save may carry: everything else on the phone is a cache.
  final Map<String, Set<String>> newRows = <String, Set<String>>{};

  /// True once he adds, renames, moves, re-pictures or deletes a category on
  /// this device. Categories reach the account only after that: the app's
  /// built-in tree is a starting point for an empty ledger, never something it
  /// writes over his own.
  bool categoriesDirty = false;

  /// Rows he edited on this device that the account holds in its own web shape.
  /// Those rows are normally left alone on a save - they are the web app's own
  /// - but once he changes one here, his change is the reason to write it, and
  /// without this it never left the phone at all.
  final Map<String, Set<String>> editedRows = <String, Set<String>>{};

  void noteEdit(String key, String id) {
    editedRows.putIfAbsent(key, () => <String>{}).add(id);
    _engineWrite(key, id, removed: false);
  }

  bool _edited(String key, String id) =>
      (editedRows[key] ?? const <String>{}).contains(id);

  /// The rows a message wrote without a confirmed account, or on a word two
  /// banks share. They carry the review mark in their source and wait for him
  /// to say where they belong. Nothing here changes them on its own.
  /// The review list is the rows that need an account, and only those.
  ///
  /// It used to be every row the automation marked, and the mark is set for
  /// more than one reason: a guessed category, a transfer whose other end it
  /// could not name, a message that named no account. A row that already sits
  /// on an account has moved money - there is nothing here for him to do with
  /// it, and the card's own sentence ("no balance moved, pick one") was false
  /// about it. That is the row he photographed: a transfer already recorded,
  /// still asking to be placed.
  List<Entry> get smsNeedsReview => data.entries
      .where(
        (Entry e) =>
            (e.source.startsWith('sms|review|') || sms.review.contains(e.id)) &&
            !_hasAccount(e),
      )
      .toList()
    ..sort((Entry a, Entry b) => b.date.compareTo(a.date));

  /// A row is placed when its account is one of his and still here. An account
  /// he deleted leaves the row asking again, which is the truth.
  bool _hasAccount(Entry e) =>
      e.accountId.isNotEmpty && data.accountOf(e.accountId) != null;

  /// He cleared a row off the review list himself.
  ///
  /// Deleting the row alone would not hold: the message is still in the inbox,
  /// and the next read would write it again as a brand-new row. So the message
  /// is remembered as dismissed by its transaction key, the mark of what it
  /// wrote goes with it, and the reader leaves it alone from then on.
  Future<String?> dismissReviewRow(String entryId) async {
    final List<String> keys = <String>[
      for (final MapEntry<String, String> w in sms.written.entries)
        if (w.value == entryId) w.key,
    ];
    // The dismissal and the removal are one act: the row goes from this phone
    // and the message is not written again. The account's copy follows, and if
    // it cannot be reached the tombstone above already keeps it from coming
    // back on the next read - the row he cleared stays cleared either way.
    for (final String k in keys) {
      sms.dismissed.add(k);
      sms.written.remove(k);
      sms.collapsed.remove(k);
    }
    sms.review.remove(entryId);
    settingsChanged.add('automation');
    noteRemoval('entries', entryId);
    for (final Entry e in data.entries) {
      if (e.id == entryId) _dropPicture(e.pic);
    }
    data.entries.removeWhere((Entry e) => e.id == entryId);
    notifyListeners();
    await persist(wait: true);
    if (accountToken.isEmpty) return null;
    return removeFromAccount('entries', entryId);
  }

  /// He picked the account for a row the automation could not place. The row
  /// moves to that account and leaves the review list; nothing else about it
  /// changes.
  Future<void> setEntryAccount(String entryId, String accountId) async {
    final int at = data.entries.indexWhere((Entry e) => e.id == entryId);
    if (at < 0 || accountId.isEmpty) return;
    final Entry e = data.entries[at];
    if (e.accountId == accountId && !e.source.startsWith('sms|review|')) return;
    data.entries[at] = e.copyWith(
      accountId: accountId,
      source: e.source.replaceFirst('sms|review|', 'sms|'),
    );
    if (sms.review.remove(entryId)) settingsChanged.add('automation');
    // An edit of a row the account already holds, not a new one.
    noteEdit('entries', entryId);
    await persist(wait: true);
  }

  void noteNewRow(String key, String id) {
    newRows.putIfAbsent(key, () => <String>{}).add(id);
    _engineWrite(key, id, removed: false);
  }

  void noteRemoval(String key, String id) {
    removedRows.putIfAbsent(key, () => <String>{}).add(id);
    _engineWrite(key, id, removed: true);
  }

  /// The engine, when one is attached. Every mutation above already says which
  /// row it touched, so this is the one seam the sync needs: nothing else in
  /// the store has to learn about rows.
  ///
  /// Attaching it is a deliberate act, because until a remote exists the
  /// document is still the only place a save lands.
  /// Put this device on the account's database.
  ///
  /// Called when a session exists - after signing in, or at launch when one was
  /// restored. It sets the mode the whole store reads and marks the session as
  /// an account one, but it deliberately does NOT invent a token: the old
  /// server is not spoken to in this mode, and a made-up token is how a request
  /// nobody wants gets sent.
  Future<bool> enterDatabaseMode() async {
    // No live session means there is no account to enter. Without this the app
    // opened an account it could not read: the queries went out unauthenticated,
    // the row policies answered with nothing, and nothing was drawn as "no
    // accounts yet" over a ledger that was intact on the server.
    if (!hasSupabaseSession && accountToken.isEmpty) return false;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // The address this phone was last signed in with has to be stamped before
    // the new one overwrites it. Without that the guard compares the new
    // address with itself, calls the phone its own, and a second account
    // inherits the first one's ledger - which is the defect it exists for.
    final String previous = (prefs.getString(kEmail) ?? '')
        .trim()
        .toLowerCase();
    final String next = accountEmail.trim().toLowerCase();
    addressBeforeSignIn = previous;
    if (previous.isNotEmpty &&
        next.isNotEmpty &&
        previous != next &&
        (prefs.getString(kDocOwner) ?? '').isEmpty) {
      await prefs.setString(kDocOwner, previous);
    }
    databaseMode = true;
    session = 'account';
    accountToken = '';
    accountNeedsReauth = false;
    gateNotice = '';
    notifyListeners();
    await persistIdentity();
    return true;
  }

  /// The session this phone was signed in with is gone: the account's client
  /// holds no session, and the stored flag is the only thing left of it.
  ///
  /// Ending it here is what keeps the gate honest. The rows on the phone stay
  /// where they are, and so does the address, so the sign-in screen comes back
  /// with his address in it and one line saying what happened, instead of an
  /// empty Home that reads as lost data.
  Future<void> endExpiredSession() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(kToken);
    await prefs.remove(kSession);
    databaseMode = false;
    session = '';
    accountToken = '';
    accountNeedsReauth = false;
    gateNotice = 'session';
    notifyListeners();
  }

  /// What the gate says above the form when it was not reached by a plain
  /// sign-out: '' for nothing, 'session' for a session that ended by itself.
  String gateNotice = '';

  /// True when this device is on the account's database. Set at launch from
  /// the session, and it is what keeps the old document path from running
  /// beside the new one: two persistence paths is exactly how a ledger gets
  /// lost twice.
  bool databaseMode = false;

  SyncEngine? engine;

  void attachEngine(SyncEngine e) => engine = e;

  /// How the engine is built for a signed-in user. A function rather than a
  /// direct call so a test can hand in a fake remote and prove the cutover
  /// without a network.
  SyncEngine? Function(Ledger ledger)? engineFactory;

  /// The device's ledger, as the cache holds it. Kept here so the projection
  /// and the engine read the same rows.
  Ledger? ledgerCache;

  /// The cutover: build the engine for the signed-in user, attach it, sync, and
  /// show what came back.
  ///
  /// A guest has no engine and this does nothing: a guest's data never leaves
  /// the device. Returns false when there is no session, which is the guest
  /// path rather than an error.
  Future<bool> connectAccount() async {
    if (databaseMode && !usingDemoData) {
      accountLoading = true;
      accountLoadError = '';
      notifyListeners();
    }
    try {
      // A read that never returns is worse than one that fails: the screen
      // waits forever with no word, which is what a session arriving from a
      // link used to do. The wait is bounded here and the screen is told, so a
      // person sees a sentence and a way back instead of a still card.
      return await _connectAccount().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          lastSyncError = 'the account read did not finish';
          accountLoadError = lastSyncError;
          return false;
        },
      );
    } finally {
      accountLoading = false;
      notifyListeners();
    }
  }

  /// Ask the account again after a read that did not finish.
  Future<bool> reloadAccount() => connectAccount();

  /// Send what the account has not taken yet: the rows a refused or unfinished
  /// sync left on the phone. Called when the app comes back to the front, so a
  /// phone that lost its connection while he was typing catches up without him
  /// closing and opening the app.
  Future<void> retryPendingSync() async {
    if (!databaseMode || engine == null || usingDemoData) return;
    await _syncEngine();
  }

  Future<bool> _connectAccount() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // Before anything is read: a phone that holds another account's rows sets
    // them aside. The sync merges into this ledger, so a leftover row would be
    // shown as this account's and pushed up as its own. This is the call that
    // was missing: the rule was written and tested, and never wired in, which
    // is how two accounts on one phone showed the same data.
    String? refused;
    try {
      refused = await scopeDocumentToAccount();
    } catch (_) {
      // The guard must never be the reason a sign-in cannot finish: a phone
      // that cannot be read is opened as it is, and the next launch tries the
      // guard again.
      refused = null;
    }
    if (refused != null) {
      lastSyncError = refused;
      return false;
    }
    final Ledger ledger;
    if (ledgerCache != null) {
      ledger = ledgerCache!;
      // The account is open, so a banner left by a signed-out first frame no
      // longer describes anything on the screen.
      localLocked = false;
    } else {
      final CacheRead cache = await LocalCache.secure(
        prefs,
        account: (prefs.getString(kEmail) ?? '').trim(),
      );
      ledger = cache.ledger;
      // The banner follows this account's copy: it clears the moment the copy
      // opens, and it stays only if this account's own key cannot open it.
      localLocked = cache.locked;
    }
    ledgerCache = ledger;
    final SyncEngine? built = (engineFactory ?? (Ledger l) => null)(ledger);
    if (built == null) return false;
    attachEngine(built);
    // What he changed before this launch had read the account goes into the
    // ledger before the pull, so it travels up in the same sync instead of
    // being replaced by the rows that come back.
    _flushHeld();
    final SyncReport report = await built.sync();
    lastPullRows = report.pulled;
    // An account that holds nothing starts on the standard tree, and the rows
    // are written as rows so the categories exist on the server too: an entry
    // points at a category by id, and a category that is only drawn on the
    // phone is an entry the database will refuse.
    final bool seeded = _seedCategoriesIfEmpty(ledger);
    // The standard tree going up is housekeeping, not a save he made: a refusal
    // there must not put a toast on Home every time the app opens.
    if (seeded) unawaited(_syncEngine(announce: false));
    // What the database holds is what the screens show: the projection is the
    // one path from rows to the model.
    data = projectLedger(ledger, settings: data.settings, month: data.month);
    _adoptIncomeId();
    // The rows the old rules wrote are re-filed before anything is sent: a
    // transfer the table cannot take, and money spent wearing the Transfer
    // category. Then a row an earlier build left refused is asked for again
    // with the row as it stands, so the fix reaches the rows it was written
    // for instead of waiting for him to tap "Try again" over rows he did not
    // make.
    await refileAutomationRows();
    if (refreshParkedRows() > 0) {
      await _syncEngine(announce: false);
      _clearSettledRefusals();
    }
    // His names and his picture's key are on the account's own row,
    // so they come back on any phone. Read after the rows, because the profile
    // row is one of them.
    await pullProfile();
    // The account's own start day is only known now: the phone's default was a
    // calendar month, and the period has to be the one that holds today under
    // his rule, not under the default.
    openOnCurrentPeriod();
    notifyListeners();
    if (report.error.isNotEmpty) {
      // 'no session' is a code from the engine, not a sentence for a person:
      // the screen says it in his own language, and it says what to do.
      final String said = report.error == 'no session'
          ? (uiLang == 'ar'
                ? 'مفيش جلسة مفتوحة على الحساب. سجّل دخول تاني وكل حاجة زي ما هي.'
                : 'No session is open on the account. Sign in again and everything is as it was.')
          : report.error;
      lastSyncError = said;
      accountLoadError = said;
    }
    // What the account just sent is kept for the next launch's first frame.
    //
    // Written whenever there is something to keep - **not** only when the sync
    // was perfect. A single table the database refuses (a column that is not
    // there, a table that was never created) sets an error on the report, and
    // gating the copy on "no errors at all" meant a phone with one bad table
    // wrote no copy on any launch and opened on a shape for ever. What is kept
    // is the projection of the rows that did arrive, which is what the account
    // holds for everything it answered for.
    if (usingDemoData) {
      cacheNote = 'not kept · demo rows';
    } else if (data.accounts.isEmpty && data.entries.isEmpty) {
      // Nothing to keep, and an empty copy must not replace a good one.
      cacheNote = 'nothing to keep';
    } else {
      try {
        await DisplayCache.save(prefs, owner: accountEmail, data: data);
        cacheNote = 'written · ${_copySize()}';
      } catch (e) {
        cacheNote = 'error: $e';
      }
    }
    return true;
  }

  /// The address this phone was signed in with before the sign-in that is
  /// opening now. Read before the new one is persisted.
  String addressBeforeSignIn = '';

  /// Puts the standard category tree into a ledger that has none, as real
  /// rows with fresh ids, and returns whether it did.
  ///
  /// The standard tree, without ever making a second copy of it.
  ///
  /// The ids have to be made here rather than taken from the tree: the tree's
  /// ids are names ('food'), and the column is a uuid. A category that already
  /// exists is matched by its name and its parent and its own id is used, so a
  /// tree planted by an earlier build - with ids this build would not choose -
  /// is never duplicated beside itself. Only a name that is not there is added.
  ///
  /// The id a new row gets comes from the seed's own name through [uuidOf], so
  /// a row that came from the web document still finds `food`.
  /// The account this session has already planted the shipped tree for.
  ///
  /// Once the tree has been asked for, it is not asked for again in this
  /// session, even if a read that ran while those rows were still in flight
  /// comes back without them. On a new account the second asking was a second
  /// hundred rows in the queue, ahead of the first thing the person saved.
  String _seededFor = '';

  bool _seedCategoriesIfEmpty(Ledger ledger) {
    final SyncEngine? e = engine;
    if (e == null || usingDemoData) return false;
    final String scope = _seedScope();
    if (_seededFor == scope && scope.isNotEmpty) return false;
    final List<Row> existing = ledger.visible('categories');
    // A tree that is already there is his: an account that came from the web,
    // or one an earlier build planted with ids this build would not choose. The
    // seed never runs beside it, so it can never sit down as a second copy.
    if (existing.isNotEmpty) return false;
    // And a tree that is on its way is not missing. The ledger is rebuilt from
    // what the account holds, and that read can run while the rows this device
    // just seeded are still in the outbox: the screen then shows an empty tree
    // and the seed asks for it a second time. On a new account that was a
    // hundred rows asked for twice, with the first save he made sitting behind
    // them in the queue.
    if (ledger.outbox.any((SyncOp op) => op.table == 'categories')) {
      return false;
    }
    // What the account already calls each of these, by name and by parent.
    final Map<String, String> byName = <String, String>{};
    for (final Row r in existing) {
      final String parent = '${r['parent_id'] ?? ''}';
      for (final String key in <String>['name_en', 'name_ar']) {
        final String name = '${r[key] ?? ''}'.trim().toLowerCase();
        if (name.isEmpty) continue;
        byName.putIfAbsent('$parent|$name', () => '${r['id']}');
      }
    }
    final Map<String, String> idOf = <String, String>{};
    for (final CatSeed seed in kCategoryTree) {
      final String parentId = seed.parent.isEmpty
          ? ''
          : (idOf[seed.parent] ?? '');
      final String found =
          byName['$parentId|${seed.en.trim().toLowerCase()}'] ??
          byName['$parentId|${seed.ar.trim().toLowerCase()}'] ??
          '';
      idOf[seed.id] =
          found.isNotEmpty ? found : uuidOf('$scope:${seed.id}');
    }
    final List<CatSeed> ordered = <CatSeed>[
      for (final CatSeed seed in kCategoryTree)
        if (seed.parent.isEmpty) seed,
      for (final CatSeed seed in kCategoryTree)
        if (seed.parent.isNotEmpty) seed,
    ];
    int order = existing.length;
    bool added = false;
    for (final CatSeed seed in ordered) {
      final String id = idOf[seed.id] ?? uuidOf('$scope:${seed.id}');
      final bool there = existing.any((Row r) => '${r['id']}' == id);
      if (there) continue;
      final Category c = Category(
        id: id,
        en: seed.en,
        ar: seed.ar,
        group: seed.parent.isEmpty ? '' : (idOf[seed.parent] ?? ''),
        icon: seed.icon,
      );
      // Asked for as an upsert, not an add: the ids are derived from the
      // account, so a seed that runs a second time is asking for rows that are
      // already there. Sent as an add, the database answers duplicate key and
      // the first sync of a new account fills with refusals.
      e.upsert('categories', categoryRow(c, sortOrder: order++),
          onConflict: 'id');
      added = true;
    }
    if (added && scope.isNotEmpty) _seededFor = scope;
    return added;
  }

  /// Who the shipped tree is seeded for.
  ///
  /// Its ids are derived from this because `categories.id` is unique across the
  /// whole table: a shared id belongs to whichever account seeded it first, and
  /// every account after that one is refused with a duplicate key on a row the
  /// row policies will not even show it. That refusal is what stopped a new
  /// account's first sync dead - the account row behind it never went up
  /// either. Deriving the ids from the account gives each account its own tree
  /// without a schema change, and it is still deterministic, so a reinstall
  /// seeds the same ids again instead of a second copy.
  String _seedScope() {
    try {
      final String id = supabaseUserId.trim();
      if (id.isNotEmpty) return id;
    } catch (_) {
      // No client in this build: the address below still scopes the tree.
    }
    return accountEmail.trim().toLowerCase();
  }

  /// The income root of the account that is open, by the names the tree ships
  /// with. Read after the rows are projected, so every check that asks
  /// [isIncomeId] gets this account's id rather than a constant that only the
  /// first account ever owned.
  void _adoptIncomeId() {
    for (final Category c in data.categories) {
      if (c.group.isNotEmpty) continue;
      final String en = c.en.trim().toLowerCase();
      if (en == 'income' || c.ar.trim() == 'الدخل') {
        incomeCategoryId = c.id;
        return;
      }
    }
  }

  /// The row a screen-level change becomes.
  ///
  /// Every table the app writes has a row here: a budget's identity is the
  /// category it belongs to, and a category's is its own id. They used to
  /// travel only inside the document, and the document is what wrote over them.
  Row? _rowOf(String key, String id) {
    switch (key) {
      case 'entries':
        for (final Entry e in data.entries) {
          if (e.id == id) return entryRow(e);
        }
        return null;
      case 'installments':
        for (final Installment p in data.installments) {
          if (p.id == id) return installmentRow(p);
        }
        return null;
      case 'installment_payments':
        // Filed as `<plan id>:<period>`, the identity the ledger gives it.
        final int at = id.lastIndexOf(':');
        if (at <= 0) return null;
        final String planId = id.substring(0, at);
        final String period = id.substring(at + 1);
        for (final Installment p in data.installments) {
          if (p.id != planId) continue;
          for (final InstallmentPayment pay in p.schedule) {
            if (pay.month != period) continue;
            return installmentPaymentRow(
              planId: p.id,
              payment: pay,
              dueOn: pay.date,
              paid: p.paidMonths.contains(pay.month),
              paidAt: p.paidMonths.contains(pay.month)
                  ? DateTime.now().toUtc().toIso8601String()
                  : '',
            );
          }
        }
        return null;
      case 'accounts':
        for (final Account a in data.accounts) {
          if (a.id == id) return accountRow(a);
        }
        return null;
      case 'goals':
        for (final Goal g in data.goals) {
          if (g.id == id) return goalRow(g);
        }
        return null;
      case 'bills':
        for (final Bill b in data.bills) {
          if (b.id == id) return billRow(b);
        }
        return null;
      case 'budgets':
        final double? amount = data.budgets[id];
        return amount == null ? null : budgetRow(id, amount);
      case 'categories':
        for (int i = 0; i < data.categories.length; i++) {
          if (data.categories[i].id == id) {
            return categoryRow(data.categories[i], sortOrder: i);
          }
        }
        return null;
      default:
        return null;
    }
  }

  /// A change he made in the moment before this launch had read the account.
  ///
  /// The screen shows the account's own last answer from the first frame, so a
  /// row is editable a moment before the engine exists. Writing that change
  /// into the model alone loses it: the pull lands a second later and replaces
  /// the model. The row itself is held here - not its id - and goes up in the
  /// same sync that the pull rides in on.
  final List<_HeldWrite> _held = <_HeldWrite>[];

  void _flushHeld() {
    final SyncEngine? e = engine;
    if (e == null || _held.isEmpty) return;
    final List<_HeldWrite> writes = List<_HeldWrite>.from(_held);
    _held.clear();
    for (final _HeldWrite w in writes) {
      try {
        if (e.ledger.byId(w.key, rowKey(w.key, w.row)) == null) {
          e.insert(w.key, w.row);
        } else {
          e.update(w.key, rowKey(w.key, w.row), w.row);
        }
      } catch (_) {
        // The engine reports its own refusals; a held row that cannot be
        // queued must not break the launch.
      }
    }
  }

  /// Send one change through the engine. A row the ledger has never seen is an
  /// insert; one it holds is an update carrying its revision. A failure here
  /// never breaks the save that caused it: the document is still written, and
  /// the next sync reads the ledger.
  /// One bill period as a row on the account.
  ///
  /// A paid month is a row in `bill_periods`, not a column on the bill. A
  /// payment that came from a transaction is written by the entry; a month he
  /// marked paid himself has no transaction behind it, so nothing else would
  /// ever write it - and the next launch read the bill as unpaid again, which
  /// is the mark that would not stay.
  void _engineWritePeriod(String billId, String month, {required bool removed}) {
    if (month.isEmpty || billId.isEmpty) return;
    final Row row = periodRow(billId, month);
    final SyncEngine? e = engine;
    if (e == null || usingDemoData) {
      if (!usingDemoData && !removed) _held.add(_HeldWrite('bill_periods', row));
      return;
    }
    try {
      final String k = rowKey('bill_periods', row);
      if (removed) {
        if (e.ledger.byId('bill_periods', k) != null) e.remove('bill_periods', k);
        return;
      }
      if (e.ledger.byId('bill_periods', k) == null) {
        e.insert('bill_periods', row);
      } else {
        e.update('bill_periods', k, row);
      }
    } catch (_) {
      // The save already landed on the phone; a row that cannot be queued is
      // reported by the engine's own notices.
    }
  }

  void _engineWrite(String key, String id, {required bool removed}) {
    final SyncEngine? e = engine;
    if (e == null || usingDemoData) {
      // Not dropped: held until the engine is attached a moment from now.
      if (!usingDemoData && !removed) {
        final Row? waiting = _rowOf(key, id);
        if (waiting != null) _held.add(_HeldWrite(key, waiting));
      }
      return;
    }
    try {
      final Row? row = _rowOf(key, id);
      if (removed) {
        if (row == null) return;
        e.remove(key, rowKey(key, row));
        return;
      }
      if (row == null) return;
      if (e.ledger.byId(key, rowKey(key, row)) == null) {
        e.insert(key, row);
      } else {
        e.update(key, rowKey(key, row), row);
      }
    } catch (_) {
      // The save already landed; a sync that cannot queue is reported by the
      // engine's own notices, not by refusing the user's edit.
    }
  }

  void _schedulePush() {
    // On the database, a save goes out through the engine shortly after the
    // typing stops. It used to return here, which is why an entry could sit on
    // the phone looking saved while the server had never heard of it.
    if (databaseMode) {
      if (usingDemoData) return;
      // The profile is a row on the account like any other, and it is what the
      // next device reads. It goes out on the same save, before the engine.
      unawaited(_pushProfile());
      // The row is written first, without a picture it cannot see yet, and the
      // pictures follow it: a file that is slow or refused must never keep an
      // entry off the account.
      if (engine == null) {
        unawaited(_sendLocalPictures());
        return;
      }
      // The save goes out at once: the window between what he typed and what
      // the account holds is the one place a lost phone costs him a row. The
      // timer that follows only catches a change that arrived while the first
      // write was still in flight.
      unawaited(
        _syncEngine().whenComplete(() {
          notifyListeners();
          unawaited(_sendLocalPictures());
        }),
      );
      _pushTimer?.cancel();
      _pushTimer = Timer(const Duration(seconds: 2), () async {
        await _syncEngine();
        notifyListeners();
      });
      return;
    }
    // The old server's push needs its own token; a session without one is a
    // database session, and the engine is what writes there.
    if (accountToken.isEmpty || usingDemoData) return;
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(seconds: 2), _runPush);
  }

  /// One write at a time. A change that lands while a write is in flight does
  /// not cancel it and is not dropped: the write finishes, and a second one
  /// runs after it carrying everything that changed in between.
  /// One engine sync, after a save. The rows are already on the phone; this is
  /// what puts them on the server, and what reports it when it cannot.
  Future<void> _syncEngine({bool announce = true, bool pull = true}) async {
    final SyncEngine? running = engine;
    if (running == null || !databaseMode) return;
    final SyncReport report = await running.sync(pull: pull);
    offline = report.offline;
    // What the server said about a single row is as much a failure as a sync
    // that could not run: a row it refused is a row that is not saved, and the
    // screen that asked has to hear it in the server's own words.
    // The seed's own refusals are the app's housekeeping; what he saved comes
    // first. Otherwise a refused category tree hid the sentence about the
    // account he had just tried to save.
    final List<String> parked = <String>[
      for (final Notice n in running.takeNotices())
        if (n.kind == 'parked') n.detail,
    ];
    final List<String> his = <String>[
      for (final String d in parked)
        if (!d.startsWith('categories:')) d,
    ];
    final String refused = (his.isEmpty ? parked : his).join(' · ');
    // His own row speaks before the app's housekeeping: a refused category
    // tree must not hide the sentence about the account he just saved.
    final String said = _refusalInHisWords(
      his.isNotEmpty
          ? his.join(' · ')
          : (report.error.isNotEmpty ? report.error : refused),
    );
    lastSyncError = said;
    // Said once, and only when it just happened: a refusal made in this run is
    // news, a row still parked from the last launch is not. Announcing it on
    // every open put a broken-looking toast on Home before he had touched
    // anything.
    if (announce &&
        said.isNotEmpty &&
        said != syncNotice &&
        report.refusedNow > 0) {
      syncNotice = said;
      showToast(said);
    }
    notifyListeners();
  }

  Future<void> _runPush() async {
    if (_inFlight != null) {
      _pushAgain = true;
      return;
    }
    _inFlight = _pushOnce();
    await _inFlight;
    _inFlight = null;
    if (_pushAgain) {
      _pushAgain = false;
      await _runPush();
    }
  }

  /// Writes what this device holds and reports what happened. Nothing is
  /// cleared unless the account took it, so a change survives a failure and is
  /// retried by itself when the network comes back.
  Future<void> _pushOnce() async {
    sync = SyncState.syncing;
    notifyListeners();
    final String? error = pushOverride != null
        ? await pushOverride!()
        : await pushToAccount();
    if (error == null) {
      lastSyncError = '';
      lastSyncedAt = DateTime.now();
      sync = SyncState.idle;
      notifyListeners();
      return;
    }
    lastSyncError = error;
    sync = SyncState.failed;
    // No queue and no later retry: this app works on a connection, and a change
    // that could not be saved is said out loud now rather than held and sent
    // later. He sees the account's own words. The next change he makes tries
    // again, because every change asks the account.
    showToast(error);
    notifyListeners();
  }

  /// Pull-to-refresh: read the account and redraw from it. It never writes, and
  /// it never throws away a change that has not been saved yet - what he
  /// changed here is merged over the account's copy and travels on the next
  /// background write. Returns null when the account was read, or the reason it
  /// was not.
  Future<String?> refreshFromAccount() async {
    if (!signedIn) return 'Not signed in.';
    // A refresh with no account open reads nothing. It used to return null,
    // which the caller read as success and printed as "Synced" - a screen
    // saying the account had been read when no engine had ever run.
    if (!databaseMode) {
      return uiLang == 'ar'
          ? 'الحساب مش مفتوح على التطبيق ده، فمفيش حاجة اتقرأت.'
          : 'The account is not open on this app, so nothing was read.';
    }
    sync = SyncState.syncing;
    notifyListeners();
    final String? error = refreshOverride != null
        ? await refreshOverride!()
        : await _refreshFromDatabase();
    if (error == null) {
      lastSyncError = '';
      lastSyncedAt = DateTime.now();
      sync = SyncState.idle;
    } else {
      lastSyncError = error;
      sync = SyncState.failed;
    }
    notifyListeners();
    return error;
  }

  /// Pull-to-refresh on the account's database: sync, then draw what came
  /// back. The document is not consulted here; it is the guest's ledger.
  Future<String?> _refreshFromDatabase() async {
    if (!databaseMode) return null;
    final SyncEngine? running = engine;
    if (running == null) return null;
    final SyncReport report = await running.sync();
    data = projectLedger(
      running.ledger,
      settings: data.settings,
      month: data.month,
    );
    notifyListeners();
    return report.error.isEmpty ? null : report.error;
  }

  Future<void> _persist() async {
    await _persistSettings();
    // The mirror does NOT run here. It used to, which meant every save of
    // anything - a category, a budget - could rewrite the bills and mark them
    // dirty: saving a category wrote his bills. It runs where a bill or a
    // payment actually changes, below.
    //
    // On the account the document is not written: the rows are the account's,
    // and a copy of them in the guest document is a copy that can be read as
    // somebody else's on the next launch. The LEDGER is written, and it is what
    // makes a save durable: a row the account has not taken yet, and the outbox
    // that will retry it, live in that file. Without it every write lived in
    // memory until the server took it, and a refused or unfinished sync died
    // with the process - which is what he hit: rows that disappeared.
    if (databaseMode) {
      _paidMarksReported = true;
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!usingDemoData) {
        final Ledger cached = ledgerCache ?? Ledger();
        seedLedger(cached, data);
        await LocalCache.save(
          prefs,
          cached,
          account: (prefs.getString(kEmail) ?? '').trim(),
        );
      }
      // Whose ledger this is. Without the stamp the next launch cannot tell its
      // own rows from another account's, and the guard would set aside the
      // phone's own data.
      final String owner = accountEmail.trim().toLowerCase();
      if (owner.isNotEmpty) await prefs.setString(kDocOwner, owner);
      syncState = 'on the account';
      return;
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      docKey(kSettings),
      jsonEncode(data.settings.toJson()),
    );
    await prefs.setString(
      docKey(kEntries),
      jsonEncode(data.entries.map((Entry e) => e.toJson()).toList()),
    );
    await prefs.setString(
      docKey(kAccounts),
      jsonEncode(data.accounts.map((Account a) => a.toJson()).toList()),
    );
    await prefs.setString(
      docKey(kCategories),
      jsonEncode(data.categories.map((Category c) => c.toJson()).toList()),
    );
    await prefs.setString(docKey(kBudgets), jsonEncode(data.budgets));
    await prefs.setString(
      docKey(kGoals),
      jsonEncode(data.goals.map((Goal g) => g.toJson()).toList()),
    );
    await prefs.setString(
      docKey(kBills),
      jsonEncode(data.bills.map((Bill b) => b.toJson()).toList()),
    );
    await prefs.setString(docKey(kSms), jsonEncode(sms.toJson()));
    await prefs.setString(docKey(kAuto), jsonEncode(auto.toJson()));
    await prefs.setString(docKey(kDemo), usingDemoData ? '1' : '0');
    await prefs.setString(
      docKey(kProfile),
      jsonEncode(<String, String>{
        'name': _profileName,
        'nameEn': _profileNameEn,
        // A key into the attachment store, never the bytes: the picture lives
        // in the app's own folder and the record only points at it.
        'avatar': _avatarKey,
      }),
    );
    _paidMarksReported = true;
    // The cache the sync will read from is kept warm from here, so it never
    // needs its own write path and can never drift from the document. The seed
    // is not mirrored: demo rows are not his data, and a cache holding them
    // would be restored as if they were.
    // A trial has no sync engine, so it keeps no ledger cache: the cache is the
    // outbox's own copy, and a trial never has anything to send. Writing one
    // would also put trial rows in the namespace the next account's sync reads.
    if (!usingDemoData && !trial) {
      final Ledger cached = Ledger();
      seedLedger(cached, data);
      await LocalCache.save(
        prefs,
        cached,
        account: (prefs.getString(kEmail) ?? '').trim(),
      );
    }
    syncState = trial ? 'on this device' : 'saved locally';
  }

  /// The address this account verified, kept on the device with the badge it
  /// earned. Only called after the server confirmed a code.
  Future<void> setEmailVerified(String address) async {
    data.settings = data.settings.copyWith(email: address, emailVerified: true);
    if (accountEmail.isEmpty) accountEmail = address;
    accountVerified = true;
    notifyListeners();
    await persist();
    await persistIdentity();
  }

  /// The budgets he erased here and that the account has not been told about
  /// yet. A budget he erased is a key absent from this device and still on the
  /// account, and a merge that unions the two maps brings it back. Writing the
  /// whole device map instead would delete a budget he changed on the web in
  /// the meantime, so the removal is carried as its own list of keys: the merge
  /// still takes the newest of both sides, and then drops these.
  final Set<String> budgetsRemoved = <String>{};

  /// The budgets he set or changed here, so only those keys are written: a
  /// budget he never touched keeps whatever the account holds, including a
  /// change made on the web while this phone was offline.
  final Set<String> budgetsTouched = <String>{};

  Future<void> saveBudgets(Map<String, double> next) async {
    for (final String id in data.budgets.keys) {
      if (!next.containsKey(id)) {
        budgetsRemoved.add(id);
        // The row is still in the model here, which is what the tombstone
        // needs: after the clear below there is no row left to name.
        noteRemoval('budgets', id);
      }
    }
    for (final String id in next.keys) {
      budgetsRemoved.remove(id);
      final double? was = data.budgets[id];
      if (was == null || (was - next[id]!).abs() > 0.0001) {
        budgetsTouched.add(id);
        data.budgets[id] = next[id]!;
        noteEdit('budgets', id);
      }
    }
    data.budgets
      ..clear()
      ..addAll(next);
    notifyListeners();
    await persist();
  }

  /// Add or replace a bill. Writes through to storage, so a bill he adds is
  /// still there after leaving the tab.
  /// Keeps the phone's bill notices in step with the bills themselves. Called
  /// after anything that changes a bill, so a paid or paused bill stops
  /// speaking and a new one starts.
  // ------------------------------------------------------------ installments --

  /// The third reminder family, kept beside the other two.
  Future<void> syncInstallmentReminders() async {
    await Reminders.syncInstallments(data.installments, lang: uiLang);
  }

  /// Writes one row the caller already built, insert or update as the ledger
  /// needs. A row's identity is its own: these two tables are named by their
  /// columns, not by the app's id, so the row is handed over whole rather than
  /// looked up again from the model after it has changed.
  void _putRow(String table, Row row) {
    final SyncEngine? e = engine;
    if (e == null || usingDemoData) return;
    try {
      final String k = rowKey(table, row);
      if (e.ledger.byId(table, k) == null) {
        e.insert(table, row);
      } else {
        e.update(table, k, row);
      }
    } catch (_) {
      // The save already landed on the phone; the engine reports its own
      // refusals, and a row that cannot be queued must not lose the plan.
    }
  }

  void _dropRow(String table, Row row) {
    final SyncEngine? e = engine;
    if (e == null || usingDemoData) return;
    try {
      final String k = rowKey(table, row);
      if (e.ledger.byId(table, k) != null) e.remove(table, k);
    } catch (_) {}
  }

  Row _paymentRowOf(Installment plan, InstallmentPayment payment, {required bool paid}) =>
      installmentPaymentRow(
        planId: plan.id,
        payment: payment,
        dueOn: payment.date,
        paid: paid,
        paidAt: paid ? DateTime.now().toUtc().toIso8601String() : '',
      );

  /// Saves a plan and its schedule. The plan row is what he typed; the payment
  /// rows are what the app worked out, one per period. A payment already paid
  /// keeps its mark when the plan is edited, and a plan shortened from twelve
  /// to ten drops the two rows it no longer has.
  Future<bool> saveInstallment(Installment plan) async {
    if (plan.validate().isNotEmpty) return false;
    final int i = data.installments.indexWhere((Installment p) => p.id == plan.id);
    final Installment? before = i >= 0 ? data.installments[i] : null;
    final Installment merged = before == null
        ? plan
        : plan.copyWith(
            paidMonths: <String>[
              for (final InstallmentPayment p in plan.schedule)
                if (before.paidMonths.contains(p.month)) p.month,
            ],
          );
    if (i >= 0) {
      data.installments[i] = merged;
    } else {
      data.installments.add(merged);
    }
    _putRow('installments', installmentRow(merged));
    for (final InstallmentPayment p in merged.schedule) {
      _putRow(
        'installment_payments',
        _paymentRowOf(merged, p, paid: merged.paidMonths.contains(p.month)),
      );
    }
    for (final InstallmentPayment p in (before?.schedule ?? const <InstallmentPayment>[])) {
      if (merged.schedule.any((InstallmentPayment q) => q.month == p.month)) continue;
      _dropRow('installment_payments', _paymentRowOf(before!, p, paid: false));
    }
    notifyListeners();
    await persist();
    await syncInstallmentReminders();
    return true;
  }

  /// Marks one payment paid. Paying the same month twice is the same payment:
  /// the plan's own list decides that, not the caller.
  Future<void> payInstallment(
    Installment plan,
    String month, {
    String entryId = '',
  }) async {
    final int i = data.installments.indexWhere((Installment p) => p.id == plan.id);
    if (i < 0 || month.isEmpty) return;
    final Installment paid = data.installments[i].payMonth(month);
    data.installments[i] = paid;
    final InstallmentPayment? payment =
        paid.schedule.where((InstallmentPayment p) => p.month == month).firstOrNull;
    if (payment != null) {
      _putRow('installment_payments', _paymentRowOf(paid, payment, paid: true));
    }
    if (entryId.isNotEmpty) noteEdit('entries', entryId);
    notifyListeners();
    await persist();
    await syncInstallmentReminders();
  }

  /// Takes a payment back. A correction, not a delete: the plan keeps its shape
  /// and only that month is unpaid again.
  Future<void> unpayInstallment(Installment plan, String month) async {
    final int i = data.installments.indexWhere((Installment p) => p.id == plan.id);
    if (i < 0 || month.isEmpty) return;
    final Installment unpaid = data.installments[i].unpayMonth(month);
    data.installments[i] = unpaid;
    final InstallmentPayment? payment =
        unpaid.schedule.where((InstallmentPayment p) => p.month == month).firstOrNull;
    if (payment != null) {
      _putRow('installment_payments', _paymentRowOf(unpaid, payment, paid: false));
    }
    notifyListeners();
    await persist();
    await syncInstallmentReminders();
  }

  /// Removes a plan and the payments that belonged to it.
  Future<void> deleteInstallment(Installment plan) async {
    final Installment? stored =
        data.installments.where((Installment p) => p.id == plan.id).firstOrNull;
    data.installments.removeWhere((Installment p) => p.id == plan.id);
    _dropRow('installments', installmentRow(stored ?? plan));
    for (final InstallmentPayment p in (stored ?? plan).schedule) {
      _dropRow('installment_payments', _paymentRowOf(stored ?? plan, p, paid: false));
    }
    notifyListeners();
    await persist();
    await syncInstallmentReminders();
  }

  Future<void> syncBillReminders() async {
    await Reminders.syncBills(
      data.bills,
      lang: uiLang,
      monthStart: data.settings.monthStart,
    );
  }

  Future<void> upsertBill(Bill bill) async {
    final int i = data.bills.indexWhere((Bill b) => b.id == bill.id);
    if (i >= 0) {
      data.bills[i] = bill;
      _mirrorPaidMarks();
      // A bill was the one row that never reached the account: it was written
      // into the phone's document and nothing else, so the next pull replaced
      // the model with the account's own list and the bill was gone. Every
      // other mutation says which row it touched; this one now says it too.
      noteEdit('bills', bill.id);
    } else {
      data.bills.add(bill);
      noteNewRow('bills', bill.id);
    }
    notifyListeners();
    await persist();
    await syncBillReminders();
  }

  /// Add or replace an entry, and follow it to its month so the screen he
  /// lands on is the month he just wrote into.
  Future<void> deleteEntry(String id) async {
    noteRemoval('entries', '$id');
    for (final Entry e in data.entries) {
      if (e.id == id) _dropPicture(e.pic);
    }
    data.entries.removeWhere((Entry e) => e.id == id);
    notifyListeners();
    await persist();
  }

  /// How many entries an account holds, so the sheet can say what goes with it.
  int entriesInAccount(String id) => data.entries
      .where((Entry e) => e.accountId == id || e.toAccountId == id)
      .length;

  /// Deletes an account and every entry filed under it, on this device and in
  /// the account's copy. An account without its entries, or entries without
  /// their account, would leave the balances on two screens disagreeing, which
  /// is the defect this round is about.
  Future<String?> deleteAccountEverywhere(String id) async {
    for (final Account a in data.accounts) {
      if (a.id == id) _dropPicture(a.pic);
    }
    final int at = data.accounts.indexWhere((Account a) => a.id == id);
    if (at < 0) return null;
    noteRemoval('accounts', id);
    final Account account = data.accounts.removeAt(at);
    final List<Entry> going = data.entries
        .where((Entry e) => e.accountId == id || e.toAccountId == id)
        .toList();
    for (final Entry e in going) {
      noteRemoval('entries', '${e.id}');
    }
    data.entries.removeWhere(
      (Entry e) => e.accountId == id || e.toAccountId == id,
    );
    notifyListeners();
    await persist();
    if (databaseMode) {
      // On the account's database the deletion is already queued on the sync
      // engine by noteRemoval above, and the old server is not spoken to in
      // this mode. Calling it anyway sent a Supabase token to an endpoint that
      // answers 401, took that refusal for "the delete failed", and put the row
      // back on the screen: a delete that had worked looked like a delete that
      // had not, and the row returned until the next pull removed it again.
      return null;
    }
    if (accountToken.isEmpty) return null;
    String? error = await removeFromAccount('accounts', id);
    for (final Entry e in going) {
      error = await removeFromAccount('entries', '${e.id}') ?? error;
    }
    if (error != null) {
      // Put it all back: an account that did not go is not gone.
      data.accounts.insert(at.clamp(0, data.accounts.length), account);
      data.entries.addAll(going);
      notifyListeners();
      await persist();
    }
    return error;
  }

  /// Deletes an entry and makes the account agree, or puts it back.
  ///
  /// A delete used to be a local hide: the row left this device's list, the
  /// account kept it, and the next read brought it back, so one screen said the
  /// entry was gone and another still counted it. A deletion is a change to the
  /// account's copy, so it is written there, and if the write does not land the
  /// row returns and the screen says so rather than showing a balance it cannot
  /// stand behind.
  Future<String?> deleteEntryEverywhere(String id) async {
    for (final Entry e in data.entries) {
      if (e.id == id) _dropPicture(e.pic);
    }
    final int at = data.entries.indexWhere((Entry e) => e.id == id);
    if (at < 0) return null;
    noteRemoval('entries', '$id');
    final Entry removed = data.entries.removeAt(at);
    sms.review.remove(id);
    _mirrorPaidMarks();
    notifyListeners();
    await persist();
    if (databaseMode) {
      // On the account's database the deletion is already queued on the sync
      // engine by noteRemoval above, and the old server is not spoken to in
      // this mode. Calling it anyway sent a Supabase token to an endpoint that
      // answers 401, took that refusal for "the delete failed", and put the row
      // back on the screen: a delete that had worked looked like a delete that
      // had not, and the row returned until the next pull removed it again.
      return null;
    }
    if (accountToken.isEmpty) return null;
    final String? error = await removeFromAccount('entries', '$id');
    if (error != null) {
      data.entries.insert(at.clamp(0, data.entries.length), removed);
      notifyListeners();
      await persist();
    }
    return error;
  }

  /// Deletes several entries and makes the account agree, in one write.
  ///
  /// Selecting a page of rows and removing them one at a time would mean one
  /// round trip per row and a half-finished list if the network gave up in the
  /// middle. This removes them all from the account's copy in a single write,
  /// and puts every one of them back if that write does not land.
  /// The rows the automation wrote, found through the only record that knows:
  /// its own map of transaction key to entry id. A row it made is shaped
  /// exactly like one he typed, so nothing else could tell them apart.
  List<Entry> get autoWrittenEntries {
    final Set<String> ids = sms.written.values.toSet();
    final List<Entry> out = <Entry>[
      for (final Entry e in data.entries)
        if (ids.contains(e.id)) e,
    ]..sort((Entry a, Entry b) => a.date.compareTo(b.date));
    return out;
  }

  /// True on the first launch that can offer the list, so he is told what the
  /// automation added instead of having to go looking for rows he recognises.
  bool pendingAutoCleanup = false;

  Future<void> markAutoCleanupSeen() async {
    pendingAutoCleanup = false;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(kAutoCleanupSeen, '1');
    notifyListeners();
  }

  /// Removes every row the automation wrote, in one write, on the account's
  /// copy as well as here.
  Future<int> removeAutoWrittenEntries() async {
    final List<String> ids = autoWrittenEntries.map((Entry e) => e.id).toList();
    if (ids.isEmpty) return 0;
    await deleteEntriesEverywhere(ids);
    sms.written.clear();
    sms.collapsed.clear();
    await _persist();
    notifyListeners();
    return ids.length;
  }

  /// Sends the tombstones a delete just queued, and nothing else.
  ///
  /// A seam, so the refusal path can be proved without a network: a test stands
  /// in for the account's answer here. Nothing in the app sets it.
  @visibleForTesting
  Future<void> Function()? flushAfterDelete;

  Future<void> _flushDelete() async {
    final Future<void> Function()? standing = flushAfterDelete;
    if (standing != null) {
      await standing();
      return;
    }
    await _syncEngine(announce: false);
  }

  /// What a delete actually did, row by row.
  ///
  /// A delete that half works must not read as a delete that worked. The rows
  /// the account would not take come back with its own words for each of them,
  /// so the screen can say "deleted 3 of 4" and put the fourth back where it
  /// was, instead of saying "deleted" over a row that is still there.
  Future<EntryDeleteOutcome> deleteEntriesEverywhere(List<String> ids) async {
    if (ids.isEmpty) return const EntryDeleteOutcome();
    // Only rows the ledger actually holds. An id that is already gone - deleted
    // on another device, or twice from here - would queue a tombstone for a row
    // that is not there, and the account would refuse it.
    final Set<String> known = <String>{for (final Entry e in data.entries) e.id};
    final Set<String> going = <String>{
      for (final String id in ids)
        if (known.contains(id)) id,
    };
    if (going.isEmpty) return const EntryDeleteOutcome();
    final List<Entry> removed = data.entries
        .where((Entry e) => going.contains(e.id))
        .toList();
    // A row is not named by its id in the account: an entry is named there by
    // the id the database gave it, and a refusal comes back naming that. The
    // mapping is taken while the rows are still on the screen, so a row the
    // account would not delete can be found again and put back.
    final Map<String, String> keyOf = <String, String>{};
    for (final Entry e in removed) {
      final Row? row = _rowOf('entries', e.id);
      keyOf[row == null ? e.id : rowKey('entries', row)] = e.id;
    }
    final Set<String> goingKeys = keyOf.keys.toSet();
    for (final String id in going) {
      noteRemoval('entries', id);
    }
    data.entries.removeWhere((Entry e) => going.contains(e.id));
    for (final String id in going) {
      sms.review.remove(id);
    }
    _mirrorPaidMarks();
    notifyListeners();
    await persist();

    if (databaseMode) {
      // On the account's database the deletion is queued on the sync engine by
      // noteRemoval above, and the old server is not spoken to in this mode.
      // Calling it anyway sent a Supabase token to an endpoint that answers 401,
      // took that refusal for "the delete failed", and put the row back on the
      // screen: a delete that had worked looked like a delete that had not.
      //
      // The tombstones are sent now rather than whenever the next save happens,
      // because "deleted" is a sentence about the account: it is only true once
      // the account has taken the row, and a refusal has to name its own row.
      await _flushDelete();
      final SyncEngine? e = engine;
      final Map<String, String> refused = <String, String>{};
      final Set<String> refusedKeys = <String>{};
      if (e != null) {
        for (final SyncOp op in e.ledger.outbox) {
          if (op.table != 'entries' ||
              !goingKeys.contains(op.rowId) ||
              !op.parked) {
            continue;
          }
          refused[keyOf[op.rowId] ?? op.rowId] =
              op.refusal.isEmpty ? 'not-kept' : op.refusal;
          refusedKeys.add(op.rowId);
        }
      }
      if (refused.isNotEmpty) {
        // A row the account would not delete is still his. Its tombstone is
        // cleared and the parked operation dropped, so nothing tries it again
        // behind his back, and it comes back on the screen where it was.
        for (final String key in refusedKeys) {
          e?.ledger.tombstones['entries']?.remove(key);
          e?.ledger.outbox.removeWhere(
            (SyncOp op) => op.table == 'entries' && op.rowId == key,
          );
        }
        final Set<String> back = refused.keys.toSet();
        data.entries.addAll(removed.where((Entry entry) => back.contains(entry.id)));
        _mirrorPaidMarks();
        notifyListeners();
        await persist();
      }
      return EntryDeleteOutcome(
        deleted: <String>[
          for (final String id in going)
            if (!refused.containsKey(id)) id,
        ],
        refused: refused,
      );
    }

    if (accountToken.isEmpty) {
      return EntryDeleteOutcome(deleted: going.toList());
    }
    // The old server takes a set and answers once, so it is asked row by row
    // here: a set that fails answers nothing about which of its rows are gone,
    // and putting back a row the server did delete is the same lie in reverse.
    final List<String> done = <String>[];
    final Map<String, String> refused = <String, String>{};
    for (final String id in going) {
      final String? error = await removeFromAccount('entries', null, ids: <String>{id});
      if (error == null) {
        done.add(id);
      } else {
        refused[id] = error;
      }
    }
    if (refused.isNotEmpty) {
      final Set<String> back = refused.keys.toSet();
      data.entries.addAll(removed.where((Entry entry) => back.contains(entry.id)));
      _mirrorPaidMarks();
      notifyListeners();
      await persist();
    }
    return EntryDeleteOutcome(deleted: done, refused: refused);
  }

  /// The database's overdraft refusal, in the words he already chose.
  ///
  /// The trigger raises MD001 or MD002 and puts the account, the money and the
  /// currency in its details. As it arrives that is an English blob with a code
  /// on the end, on a screen that may be Arabic. The app refuses the same
  /// movement before it writes and says so in a sentence of his; this turns the
  /// database's copy of that refusal into the same sentence, with the same
  /// numbers, because it is the same rule deciding.
  String _refusalInHisWords(String said) {
    if (!said.contains('MD001') && !said.contains('MD002')) return said;
    final MoneyStrings t = MoneyStrings(uiLang);
    final double? money = double.tryParse(_detailText(said, 'available'));
    final String amount = money == null ? '' : formatMoney(money);
    final String currency = currencyLabel(
      _detailText(said, 'currency'),
      t.ar,
    );
    final String name = _detailText(said, 'account');
    return said.contains('MD002')
        ? t.noCreditLeft(name, amount, currency)
        : t.noBalance(name, amount, currency);
  }

  /// One value out of the trigger's details, which arrive as text inside the
  /// database's message.
  static String _detailText(String said, String key) {
    final RegExpMatch? hit = RegExp(
      '"' + key + '"\\s*:\\s*"?([^",}]+)"?',
    ).firstMatch(said);
    return hit == null ? '' : hit.group(1)!.trim();
  }

  /// True when a row in either shape carries [id].
  bool _rowHasId(dynamic row, String id) {
    if (row is List && row.isNotEmpty) return '${row[0]}' == id;
    if (row is Map) return '${row['id']}' == id;
    return false;
  }

  /// Takes one row out of the account's own copy and writes it back, on the
  /// revision it was read at. Nothing else in the copy is touched: the payload
  /// sent is the account's, minus that row, so a removal cannot re-add anything.
  Future<String?> removeFromAccount(
    String key,
    String? id, {
    Set<String>? ids,
  }) async {
    final Set<String> going = ids ?? <String>{if (id != null) id};
    if (going.isEmpty) return null;
    if (accountToken.isEmpty) return null;
    final DataResult read = await const MoneyApiClient().fetchData(
      accountToken,
    );
    if (!read.ok) {
      return read.unreachable
          ? 'Could not reach the account.'
          : (read.message ?? 'Could not read the account.');
    }
    Map<String, dynamic> remote = decodePayload(
      (read.payload!['data'] as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
    final dynamic list = remote[key];
    if (list is! List) return null;
    final List<dynamic> kept = <dynamic>[
      for (final dynamic row in list)
        if (!going.any((String one) => _rowHasId(row, one))) row,
    ];
    if (kept.length == list.length) return null; // already gone on the account
    remote[key] = kept;
    noteAccountCopy(remote);
    DataResult wrote = await const MoneyApiClient().putData(
      accountToken,
      base: read.rev,
      data: encodePayload(remote),
    );
    if (wrote.conflict) {
      remote = decodePayload(wrote.conflictData ?? <String, dynamic>{});
      final dynamic theirs = remote[key];
      if (theirs is List) {
        remote[key] = <dynamic>[
          for (final dynamic row in theirs)
            if (!going.any((String one) => _rowHasId(row, one))) row,
        ];
      }
      noteAccountCopy(remote);
      wrote = await const MoneyApiClient().putData(
        accountToken,
        base: wrote.conflictRev,
        data: encodePayload(remote),
      );
    }
    if (!wrote.ok) {
      return wrote.unreachable
          ? 'Could not reach the account.'
          : (wrote.message ?? 'The account did not accept the change.');
    }
    serverRev = wrote.rev;
    return null;
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  /// Writes one entry. Returns false when it was refused, so the screen can
  /// stay open instead of closing on a row that was never written.
  Future<bool> upsertEntry(Entry entry) async {
    // A transfer moves one number from one account to another, so both ends
    // have to be the same currency. The picker only offers accounts in the same
    // currency, and this is the refusal behind it: a row that arrives another
    // way - an import, a stale screen - must not move 200 pounds into a dollar
    // account as 200 dollars.
    if (entry.type == 'xfer' && entry.toAccountId.isNotEmpty) {
      final String from = data.currencyOfAccount(entry.accountId);
      final String to = data.currencyOfAccount(entry.toAccountId);
      if (from != to) {
        // Kept for the screen that asked: it says it in its own popup, and a
        // toast behind the page said nothing anyway.
        lastRefusal = MoneyStrings(uiLang).transferCurrencyMismatch(
          currencyLabel(from, uiLang == 'ar'),
          currencyLabel(to, uiLang == 'ar'),
        );
        return false;
      }
    }
    // No account goes below zero. A card's floor is its credit limit; every
    // other kind's floor is zero. The sentence names the account and what is
    // actually in it, and the row is not written at all.
    final BalanceRefusal? refusal = refusalFor(
      data,
      accountId: entry.accountId,
      amount: entry.amount,
      kind: entry.type,
      date: entry.date,
      skipId: entry.id,
    );
    if (refusal != null) {
      lastRefusal = refusalSentence(
        refusal,
        MoneyStrings(uiLang),
        uiLang == 'ar',
      );
      return false;
    }
    lastRefusal = '';
    final int i = data.entries.indexWhere((Entry e) => e.id == entry.id);
    final bool isNew = i < 0;
    if (!isNew) {
      data.entries[i] = entry;
      noteEdit('entries', '${entry.id}');
    } else {
      data.entries.add(entry);
      noteNewRow('entries', '${entry.id}');
    }
    // Adding an entry takes him to the period he just wrote into; editing one
    // leaves the screen where it was. And the period is the one that CONTAINS
    // the date, not the calendar month it falls in: with a month that starts on
    // the 25th, an entry dated the 16th belongs to the period named for
    // November, and using the date's own month moved the whole screen forward
    // into an empty period the moment anything was saved.
    if (isNew && entry.date.length >= 10) {
      final String period = periodKeyOfDate(
        entry.date,
        data.settings.monthStart,
      );
      if (period.isNotEmpty) data.month = period;
    }
    notifyListeners();
    lastSyncError = '';
    // The row is his the moment it is on the phone; the account hears about it
    // in the background. The screen does not wait for the network to say a
    // movement was recorded.
    await persist(wait: false);
    return true;
  }

  /// Takes back a movement the account refused.
  ///
  /// A refusal is not a save that will happen later: the server says the same
  /// thing to the same row however many times it is sent. Leaving the row in
  /// the list is the row reading as saved while it is nowhere on the account,
  /// which is exactly what he saw. The form keeps what he typed, and trying
  /// again writes the same id, so a second attempt cannot become a second row.
  Future<void> discardRefusedEntry(Entry entry, {Entry? previous}) async {
    final int i = data.entries.indexWhere((Entry e) => e.id == entry.id);
    if (previous == null) {
      if (i >= 0) data.entries.removeAt(i);
    } else if (i >= 0) {
      data.entries[i] = previous;
    } else {
      data.entries.add(previous);
    }
    newRows['entries']?.remove(entry.id);
    editedRows['entries']?.remove(entry.id);
    engine?.forget('entries', uuidOf(entry.id));
    notifyListeners();
    await persist();
  }

  /// A new id for an entry.
  ///
  /// It used to be one more than the highest number on the device, which only
  /// worked while every row was a number. A row now carries the id the phone
  /// made for it before the network existed, so nothing has to be counted and
  /// two phones cannot make the same one.
  String nextEntryId() => newId();

  /// Add or replace an account, written through like the bills.
  Future<bool> saveAccount(Account account, {bool namedByUser = false}) async {
    if (namedByUser) {
      // He named this account himself. The automation stops renaming it, and
      // the name he typed is the name every later message is filed under.
      for (final SmsSource s in sms.sources) {
        if (s.accountId == account.id) {
          s.named = true;
          s.name = account.name;
        }
      }
    }
    final int i = data.accounts.indexWhere((Account a) => a.id == account.id);
    if (i >= 0) {
      data.accounts[i] = account;
      noteEdit('accounts', account.id);
    } else {
      data.accounts.add(account);
      noteNewRow('accounts', account.id);
    }
    notifyListeners();
    // Same rule as a movement: the row is his the moment it is on the phone,
    // and the account hears about it behind the screen. A sheet that waits for
    // a profile write, a picture, and eight tables to come back is a sheet that
    // looks hung.
    await persist(wait: false);
    return true;
  }

  Future<void> saveGoal(Goal goal) async {
    final int i = data.goals.indexWhere((Goal g) => g.id == goal.id);
    if (i >= 0) {
      data.goals[i] = goal;
      noteEdit('goals', goal.id);
    } else {
      data.goals.add(goal);
      noteNewRow('goals', goal.id);
    }
    notifyListeners();
    await persist();
  }

  Future<void> deleteGoal(String id) async {
    noteRemoval('goals', id);
    data.goals.removeWhere((Goal g) => g.id == id);
    notifyListeners();
    await persist();
  }

  /// A uuid, like every id this build makes: the server's columns are `uuid`,
  /// and a made-up id like `g1` refuses the whole row.
  String nextGoalId() => newId();

  String nextAccountId() => newId();

  /// Puts a backup file's ledger in place of the one here.
  ///
  /// A restore replaces; it does not move money into the ledger. That is why the
  /// no-negative-balance rule does not apply to it: a backup is the ledger as it
  /// was, and it comes back as it was. Nothing here goes through the entry path.
  Future<void> restoreBackup(MoneyData restored) async {
    data = restored;
    // Every row of a restore is a row the account has not seen under this
    // build's ids, so the diff that persist writes carries them all.
    notifyListeners();
    await persist();
  }

  /// What the old messages say, without writing anything.
  ///
  /// The key a transaction is remembered under, in both paths: the reading's
  /// own identity (day, minute, amount, direction, card), the sender and the
  /// merchant. The merchant is what keeps two purchases of the same amount on
  /// the same card on the same day apart.
  /// One transaction, one key, whoever texted it: the bank and the wallet
  /// describing the same purchase used to make two keys and two rows because
  /// the sender was in the key. It is not any more.
  /// The reference number a message carries, when it carries one. It is the
  /// strongest identity a transaction has, and the web app uses it the same
  /// way: a message with a ref is matched by the ref before anything else.
  String _smsRef(String body) {
    final RegExpMatch? m = RegExp(
      r'ref(?:erence)?[:\s]+([A-Za-z0-9]{4,})',
      caseSensitive: false,
    ).firstMatch(body);
    return m == null ? '' : m.group(1)!;
  }

  String smsTxKey(SmsReading r) => '${r.dedupeKey}|${r.merchant.toLowerCase()}';

  /// This is the web page's import: it shows what it understood, marks what is
  /// already in the ledger, and waits for him to tick. A message whose sender is
  /// not on a bank's list, or that it cannot read, is not offered at all.
  List<ImportCandidate> scanImport(List<SmsMessage> messages) {
    final List<ImportCandidate> out = <ImportCandidate>[];
    // One transaction, one row. Two things can put the same purchase in the
    // list twice: the bank resending the same text (same dedupeKey, caught by
    // `seen`), and a wallet and a bank each describing the same payment (same
    // day, amount, direction and merchant, from two different senders, caught
    // by `seenTx`). Two different merchants on the same day stay two rows, and
    // a repeat from the same sender is left alone.
    final Set<String> seen = <String>{};
    final Map<String, String> seenTx = <String, String>{};
    for (final SmsMessage m in messages) {
      final SmsReading r = parseSms(m.address, m.body, now: m.date);
      if (r.isOtp || !r.ok) continue;
      final String key = senderKey(m.address);
      // A sender he told us to ignore is not read, not held and not counted:
      // adverts and prize texts should not keep asking to be taught.
      if (sms.forSender(key)?.ignored == true) {
        continue;
      }
      final SmsSource? src = sms.forSender(key);
      final AccountMatch match = data.matchAccount(m.body);
      if (match.ambiguous) continue;
      final AutoBank? bank = auto.forMessage(m.address, m.body);
      final bool allowed =
          src != null ||
          match.account != null ||
          (bank != null && bank.accepts(m.address));
      if (!allowed) continue;
      if (!seen.add('${r.dedupeKey}|${r.merchant.toLowerCase()}')) continue;
      // Each fallback has to be a real value: an empty account id is "none",
      // and stopping on it would file the message nowhere while a bank below
      // was ready to take it.
      // The link he made on the Banks screen is the final word: a sender
      // pointed at an account writes there, whatever its id or text suggests.
      String accountId = src?.accountId ?? '';
      if (accountId.isEmpty) accountId = match.account?.id ?? '';
      if (accountId.isEmpty) accountId = bank?.accountId ?? '';
      final DateTime when = r.when == null
          ? m.date
          : DateTime(
              r.when!.year,
              r.when!.month,
              r.when!.day,
              m.date.hour,
              m.date.minute,
            );
      final String date =
          '${when.year.toString().padLeft(4, '0')}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}';
      final String dk = smsTxKey(r);
      // He took this one off the list already: offering it again would be the
      // same nag in another place.
      if (sms.dismissed.contains(dk)) continue;
      if (r.merchant.isNotEmpty) {
        final String tx =
            '$date|${r.amount.toStringAsFixed(2)}|${r.outgoing ? 'out' : 'in'}|${r.merchant.toLowerCase()}';
        final String? firstKey = seenTx[tx];
        if (firstKey != null && firstKey != key) continue;
        seenTx.putIfAbsent(tx, () => key);
      }
      // Already added: either this app wrote it, or an entry of the same day,
      // amount, direction and account is already in the ledger - which is how a
      // message imported before, or typed by hand, is recognised.
      // A message counts as already here only when the row it was written as
      // is still in the ledger. The mark on its own is not enough: a row a save
      // dropped, or one he deleted, leaves the mark behind, and the message
      // would then be refused for ever with nothing to show for it.
      final String? wroteAs = sms.written[dk];
      final bool stillHere =
          wroteAs != null && data.entries.any((Entry e) => e.id == wroteAs);
      final bool dup =
          stillHere ||
          data.entries.any(
            (Entry e) =>
                e.date == date &&
                (e.amount - r.amount).abs() < 0.005 &&
                // A transfer is already here whether the row that wrote it
                // says so or, from an older build, calls it an expense.
                (e.type == (r.outgoing ? 'out' : 'in') ||
                    (r.isTransfer && e.type == (r.outgoing ? 'xfer' : 'in'))) &&
                // Two purchases of the same amount on the same day at the same
                // card are still two purchases when the merchant differs. Only
                // the same transaction is a duplicate.
                (r.merchant.isEmpty ||
                    e.merchant.trim().isEmpty ||
                    e.merchant.trim().toLowerCase() ==
                        r.merchant.trim().toLowerCase()),
          );
      out.add(
        ImportCandidate(
          message: m,
          amount: r.amount,
          outgoing: r.outgoing,
          transfer: r.isTransfer,
          when: when,
          date: date,
          accountId: accountId,
          merchant: r.merchant.isNotEmpty
              ? r.merchant
              : (src != null && src.name.isNotEmpty ? src.name : r.bankName),
          // The bank shown is the one on HIS account, or the sender as it
          // arrived. A name from the registry is not a bank he has, and a row
          // labelled with one he never added read as a bank invented out of
          // nowhere.
          bankName: accountId.isEmpty
              ? m.address
              : (data.accountOf(accountId)?.name ?? m.address),
          dedupeKey: dk,
          dup: dup,
          noAccount: accountId.isEmpty,
        ),
      );
    }
    return out;
  }

  /// Writes the ones he ticked, through the same bookkeeping the live reader
  /// uses, so a later message from the same sender collapses instead of doubling.
  Future<int> commitImport(List<ImportCandidate> picked) async {
    int written = 0;
    final List<Entry> made = <Entry>[];
    for (final ImportCandidate c in picked) {
      if (c.dup || c.noAccount || c.accountId.isEmpty) continue;
      // The kind, the category and the fee all come from the reader, not from
      // this loop. The import used to build the row by hand, so it had no
      // category, no transfer and no fee: an IPN transfer imported by hand
      // landed as a bare expense that the account was never charged for. The
      // kind is out/in, never a transfer with one end: the table requires a
      // transfer to name the account it went to, and a bank message names none
      // of his.
      final String? ownEndId = c.transfer
          ? ownAccountNamed(c.message.body, c.accountId)
          : null;
      // The merchant the message named, not the bank it came from: the import
      // list shows the bank to help him tick the right messages, and a row
      // written with the bank's name as its merchant is a merchant the message
      // never named. The live reader leaves it empty, and the two paths have to
      // write the same row.
      final SmsReading reading = parseSms(
        c.message.address,
        c.message.body,
        now: c.when,
      );
      final bool ownEnd = ownEndId != null && ownEndId != c.accountId;
      final String kind = ownEnd ? 'xfer' : (c.outgoing ? 'out' : 'in');
      final bool already = data.entries.any(
        (Entry e) =>
            e.date == c.date &&
            // Two rows are the same purchase when their merchants are
            // compatible: equal, or one of them empty. The import list shows
            // the bank where the message named no merchant, and the row it
            // writes carries the message's own merchant - so an empty one on
            // either side is the same transaction, not a new one.
            (c.merchant.isEmpty ||
                e.merchant.trim().isEmpty ||
                e.merchant.trim().toLowerCase() ==
                    c.merchant.trim().toLowerCase()) &&
            (e.amount - c.amount).abs() < 0.005 &&
            // A row written before this build carries the transfer as an
            // expense: it is still the same movement, and the message must not
            // be written twice.
            (e.type == kind || (c.transfer && e.type == 'out')) &&
            e.accountId == c.accountId,
      );
      if (already) continue;
      final String category = smsCategoryFor(
        c.merchant,
        transfer: c.transfer || ownEnd,
        income: !c.outgoing && !c.transfer && !ownEnd,
        text: c.message.body,
      );
      final Entry entry = Entry(
        id: nextEntryId(),
        date: c.date,
        amount: c.amount,
        type: kind,
        accountId: c.accountId,
        toAccountId: ownEnd ? ownEndId : '',
        merchant: reading.merchant,
        description: c.message.body.trim(),
        // The period the row falls in, the way the reader files one: with a
        // cycle that starts on the 25th, a purchase on 20 December belongs to
        // the period named November.
        month: periodKeyOfDate(c.date, data.settings.monthStart),
        time:
            '${c.when.hour.toString().padLeft(2, '0')}:${c.when.minute.toString().padLeft(2, '0')}',
        // The same classification a live message gets, from the message's own
        // words. The import built this row by hand and left the category empty,
        // which the entry page would never allow.
        categoryId: category,
        source:
            'sms|${c.message.address}|${c.message.date.toIso8601String()}',
      );
      data.entries.add(entry);
      made.add(entry);
      // A row this device made has to say so, or the save path reads it as a
      // leftover of an old copy and never sends it: the import would show rows
      // that his account never hears about.
      noteNewRow('entries', '${entry.id}');
      sms.written[c.dedupeKey] = entry.id;
      sms.collapsed[c.dedupeKey] = sms.collapsed[c.dedupeKey] ?? 1;
      // The fee rule he taught, on an imported message too.
      _addInstapayFeeRow(
        dateStr: c.date,
        when: c.when,
        amount: c.amount,
        accountId: c.accountId,
        outgoing: c.outgoing,
        body: c.message.body,
      );
      written++;
    }
    lastImportRows = made;
    notifyListeners();
    if (written > 0) await persist();
    return written;
  }

  /// What the last import wrote. The dialog counts the rows the account holds
  /// from this list, not the number the loop wrote.
  List<Entry> lastImportRows = <Entry>[];

  /// How many of the last import's rows the account actually has: on the list,
  /// not waiting, not refused.
  int get lastImportLanded => lastImportRows
      .where(
        (Entry e) =>
            data.entries.any((Entry x) => x.id == e.id) &&
            !rowRefused('entries', e.id) &&
            !entryPending(e.id),
      )
      .length;

  /// Reads the phone's messages into the ledger.
  ///
  /// A message the reader understands is written with no question asked. A
  /// message it cannot read is held, with the reader's own reason, until he
  /// teaches it. A sender never seen before makes its own account, named from
  /// the message, so the Accounts list and this page show one model.
  /// When the app last read the phone's messages on its own. Null until it has.
  DateTime? lastAutoRead;

  /// Reads the senders he allowed and records what is new.
  ///
  /// There is no background reader in this app: Android would need a broadcast
  /// receiver and a foreground service, and the phone's own battery rules make
  /// that unreliable. So this runs when the app comes to the front, which is
  /// the moment a message he received while the app was closed can become an
  /// entry. It is the same ingest the manual import uses, so nothing can be
  /// written here that the review screen would not have written.
  /// Connects the account before the automation writes.
  ///
  /// The account is the store, so a write with no engine has nowhere to go. The
  /// headless engine the phone's receiver starts loaded the store and wrote
  /// without ever connecting it: the row lived in memory, the phone's queue was
  /// emptied, and the process ended - the message was gone and the notification
  /// said it had been recorded. Connecting is what gives the write a way to the
  /// account, and a failure here is kept so the page can say why.
  Future<void> ensureAccountEngine() async {
    if (!databaseMode || engine != null || usingDemoData) return;
    try {
      await connectAccount();
    } catch (e) {
      lastWriteError = '${e.runtimeType}: $e';
    }
  }

  /// Whether every row a write made is on the account.
  ///
  /// The push the write scheduled is awaited here first: the phone's queue is
  /// thrown away on the strength of this answer, and the process that asked can
  /// be stopped the moment it returns. A row still waiting, or one the account
  /// refused, is not on the account, and the message that produced it stays on
  /// the phone for the next open.
  Future<bool> automationLanded(List<Entry> fresh) async {
    await afterSave;
    return fresh.every(
      (Entry e) =>
          data.entries.any((Entry x) => x.id == e.id) &&
          !rowRefused('entries', e.id) &&
          !entryPending(e.id),
    );
  }

  String lastReaderLine = '';

  /// What the last background write attempt actually did.
  ///
  /// Three facts, because guessing between them has cost days: whether the
  /// attempt happened at all, whether it had a session to write with, and the
  /// failure's own words when it did not work. They are kept on the phone and
  /// shown on the automation page, because the only person who can read them
  /// is the one holding it.
  String lastWriteError = '';
  DateTime? lastWriteAt;
  bool lastWriteHadSession = false;
  int lastQueueSeen = 0;
  int lastWriteWrote = 0;

  /// Accounts a bank message has taken under the floor.
  ///
  /// A message is money that already moved, so it is recorded and never refused.
  /// When it leaves an account short, the ledger was behind, not the message,
  /// and the app says so: a movement before it is probably missing. The opening
  /// balance is never adjusted to make the numbers agree - it is the real
  /// balance at that moment and it stays fixed. The warning is the whole
  /// mechanism: he reads it and goes looking.
  List<AccountShort> shortAccounts = <AccountShort>[];

  void refreshShortAccounts() {
    final List<AccountShort> found = <AccountShort>[];
    for (final Account a in data.accounts) {
      if (a.kind == 'card') continue;
      final double v = balanceAsOf(data, a, _todayKey());
      if (v < -0.004) {
        found.add(
          AccountShort(
            accountId: a.id,
            name: a.name,
            currency: data.currencyOfAccount(a.id),
            shortBy: -v,
          ),
        );
      }
    }
    shortAccounts = found;
  }

  String _todayKey() {
    final DateTime n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  /// When the reader last wrote something with the app closed, and how many.
  DateTime? lastBackgroundAt;
  int backgroundReadCount = 0;

  /// When opening the app caught messages up, and how many. Never mixed with
  /// the line above.
  DateTime? lastCatchUpAt;
  int catchUpCount = 0;

  static const String kSmsReader = 'money-tracker.smsReader.v1';

  /// The settings, on the device, for the first frame of the next launch.
  ///
  /// Written before the database-mode return in `_persist`, because that return
  /// is what kept them off the device: on an account launch nothing was stored
  /// locally, so every cold start drew the defaults - English and the blue
  /// accent - until the profile arrived. He watched his Arabic and his teal
  /// disappear every time he opened the app.
  Future<void> _persistSettings() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      // The picture is the account's, not a preference: its path belongs on
      // the row and the bytes are a cache the launch fills again. Only what he
      // chose about the interface is written here.
      final Map<String, dynamic> mine = data.settings.toJson()..remove('avatar');
      await prefs.setString(kSettings, jsonEncode(mine));
    } catch (_) {
      // A preference that cannot be written is not worth failing a save over.
    }
  }


  /// Removes the automation rules an earlier build kept on the phone once the
  /// account holds them.
  Future<void> _clearLegacyAutomation() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(kAuto);
      await prefs.remove(kSms);
    } catch (_) {
      // Left for the next launch.
    }
  }

  /// Takes what an earlier build kept as a document off a phone that is signed
  /// in. It runs after the first frame, on the phone's own file: the rows on
  /// the screen came from the account's copy, and none of this is needed to
  /// draw them.
  /// Seals a first-frame copy an earlier build left in the clear, off the
  /// launch path. Nothing depends on it: the copy is a picture, and the next
  /// launch reads it either way.
  Future<void> _sealDisplayCopy(String owner) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await DisplayCache.secure(prefs, owner: owner);
    } catch (_) {
      // A phone that cannot seal keeps the copy as it was.
    }
  }

  Future<void> _clearLegacyDocument() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      for (final String key in <String>[
        ...allKeys,
        ...LocalCache.allKeys,
        kProfile,
      ]) {
        await prefs.remove(key);
      }
    } catch (_) {
      // A phone that cannot be read is opened as it is, and the next launch
      // tries again.
    }
  }

  void _loadSmsReader(PrefsView prefs) {
    final String? raw = prefs.getString(kSmsReader);
    if (raw == null || raw.isEmpty) return;
    try {
      final dynamic j = jsonDecode(raw);
      if (j is! Map) return;
      lastBackgroundAt = DateTime.tryParse('${j['bgAt'] ?? ''}');
      backgroundReadCount = (j['bgCount'] as num?)?.toInt() ?? 0;
      lastCatchUpAt = DateTime.tryParse('${j['cuAt'] ?? ''}');
      catchUpCount = (j['cuCount'] as num?)?.toInt() ?? 0;
      lastWriteAt = DateTime.tryParse('${j['wAt'] ?? ''}');
      lastWriteError = '${j['wErr'] ?? ''}';
      lastWriteHadSession = j['wSession'] == true;
      lastQueueSeen = (j['wQueue'] as num?)?.toInt() ?? 0;
      lastWriteWrote = (j['wWrote'] as num?)?.toInt() ?? 0;
    } catch (_) {
      // Unreadable counters read as none, which is the honest answer.
    }
  }

  /// Whether the reader is armed on the phone right now, and whether the phone
  /// would let it run. The page reads this instead of assuming.
  bool readerArmed = false;

  /// How many rows the last pull brought back, and whether it finished. Read by
  /// the startup table so a launch that shows a shape can say why.
  int lastPullRows = 0;

  /// What happened to the first-frame copy on this launch: `hit 412` when the
  /// launch drew it, `miss` when there was none for this account, and on the
  /// write side `written 412`, `nothing to keep`, `demo, not kept` or the
  /// error. One line, so a launch that shows a shape says why instead of being
  /// guessed at.
  String cacheNote = '';

  /// What the copy holds, in the words a row can print: the rows he would
  /// recognise, not every table's count. `4 entries · 1 account`.
  String _copySize() {
    final int entries = data.entries.length;
    final int accounts = data.accounts.length;
    final String e = entries == 1 ? '1 entry' : '$entries entries';
    final String a = accounts == 1 ? '1 account' : '$accounts accounts';
    return '$e · $a';
  }

  /// Whether this phone already holds rows. A screen with data on it does not
  /// need a shape: the shape is what a device with nothing shows.
  bool get hasLocalData =>
      data.accounts.isNotEmpty || data.entries.isNotEmpty;
  bool get readerWanted =>
      auto.banks.any((AutoBank b) => b.sms && b.accountId.isNotEmpty);



  Future<SmsIngestReport> ingestSms(
    List<SmsMessage> messages, {
    bool fromInbox = false,
    bool parked = false,
    bool chosen = false,
  }) async {
    // What counts as news. A sweep of the inbox is quiet about anything older
    // than a few minutes, because it is reading history. A message the phone
    // parked while the app was closed is not history: it arrived while he was
    // not looking and is only being written now, so it gets a longer window.
    final Duration fresh = parked ? AutoNotice.parked : AutoNotice.live;
    int written = 0;
    // What this read recorded, for the one notice at the end. Only messages
    // that arrived a few minutes ago qualify: an import of old messages is not
    // news and says nothing.
    final List<Wrote> justNow = <Wrote>[];
    int collapsed = 0;
    int held = 0;
    int dismissedSeen = 0;
    // A message he never taught does not wait forever: after 30 days it drops
    // off the list, so the queue stays a thing he can clear.
    final DateTime cutoff = DateTime.now().subtract(const Duration(days: 30));
    // A message whose sender is on no bank's list is not stale news: it is one
    // he has not linked yet, so it stays until he links or discards it.
    sms.held.removeWhere(
      (HeldSms h) => h.at.isBefore(cutoff) && h.reason != 'sender not allowed',
    );
    // Arming: the first read of any kind sets the line between history and
    // news. Everything older goes to the import list for him to pick from and
    // is never written on its own, which is the bug he found - opening the page
    // read his whole message store and wrote it into his ledger.
    sms.armedAt ??= DateTime.now();
    // The bank list has to know about an account he just added before the
    // first message that names it arrives.
    seedAutoBanks();
    final List<String> newAccounts = <String>[];
    final List<String> renamed = <String>[];

    for (final SmsMessage m in messages) {
      final SmsReading r = parseSms(m.address, m.body, now: m.date);
      // A code is not a transaction and is not kept anywhere.
      if (r.isOtp) continue;
      final String key = senderKey(m.address);
      // A sender he told us to ignore is not read, not held and not counted.
      if (sms.forSender(key)?.ignored == true) continue;
      SmsSource? src = sms.forSender(key);

      // A message the reader could not finish, but whose missing piece he has
      // taught this sender before, is finished here rather than held again.
      bool ok = r.ok;
      bool outgoing = r.outgoing;
      double amount = r.amount;
      if (!ok &&
          r.reason == 'no direction' &&
          src?.learnedOutgoing != null &&
          r.amount > 0) {
        ok = true;
        outgoing = src!.learnedOutgoing!;
        amount = r.amount;
      }
      // A rule he taught on a message of this shape answers the same question
      // for the next one, whichever sender it came from.
      if (!ok && r.reason == 'no direction' && r.amount > 0) {
        final String shape = ruleShape(m.body);
        for (final AutoBank b in auto.banks) {
          for (final AutoRule rule in b.rules) {
            if (rule.dir != 0 && ruleShape(rule.text) == shape) {
              ok = true;
              outgoing = rule.dir < 0;
              amount = r.amount;
              break;
            }
          }
          if (ok) break;
        }
      }

      if (!ok) {
        final bool already = sms.held.any(
          (HeldSms h) => h.sender == m.address && h.body == m.body,
        );
        if (already) continue;
        sms.held.add(
          HeldSms(
            id: 'h${m.date.millisecondsSinceEpoch}-${sms.held.length}',
            sender: m.address,
            body: m.body,
            at: m.date,
            reason: r.reason,
            amount: r.amount,
            currency: r.currency,
            merchant: r.merchant,
          ),
        );
        // The queue is part of the rules the profile carries. Without this
        // mark the patch is built from what changed, the new held message is
        // not in it, and the queue the phone wrote while the app was closed
        // dies with the process that read it - which is the "3 waiting, 0
        // recorded" line he photographed.
        settingsChanged.add('automation');
        held++;
        continue;
      }

      // An account he has given a match key owns the message it names, whatever
      // the sender is: that is how a card charge lands on the card he added
      // instead of making a second account beside it. Two accounts naming it
      // just as well is not a guess to make, so the message waits for him.
      final AccountMatch match = data.matchAccount(m.body);
      if (match.ambiguous) {
        final bool already = sms.held.any(
          (HeldSms h) => h.sender == m.address && h.body == m.body,
        );
        if (!already) {
          sms.held.add(
            HeldSms(
              id: 'h${m.date.millisecondsSinceEpoch}-${sms.held.length}',
              sender: m.address,
              body: m.body,
              at: m.date,
              reason: 'two accounts',
              amount: r.amount,
              currency: r.currency,
              merchant: r.merchant,
            ),
          );
          // The queue lives in the rules the profile carries: without this
          // mark the held message never reaches it and dies with the process.
          settingsChanged.add('automation');
          held++;
        }
        continue;
      }

      // Which bank claims this message. The sender it was told to accept, or a
      // name the message carries. A bank is what decides whether the message is
      // read at all, the way the web page's bank list does.
      final AutoBank? bank = auto.forMessage(m.address, m.body);

      // Where it goes: the account the message names, else the sender he
      // linked, else the account the bank is pointed at.
      // The sender is the routing table: each account knows the senders that
      // write into it. The message body is the fallback, for the case where a
      // sender could belong to more than one account and the last four digits
      // say which. The merchant decides nothing about the account.
      String accountId = src?.accountId ?? match.account?.id ?? '';
      if (accountId.isEmpty && bank != null) accountId = bank.accountId;

      // Who may be read: a sender he linked, a sender on a bank's list, or an
      // account whose own keys the message names. A bank that merely appears in
      // the text is not permission - it is what the page offers to link.
      final bool allowed =
          src != null ||
          match.account != null ||
          (bank != null && bank.accepts(m.address));
      // A sender he never linked is not a reason to drop money that moved: the
      // row is written and marked for review, and the page offers to link the
      // sender so the next one files itself. Only a ledger with no accounts at
      // all has nowhere to put it.
      final bool unlinked = !allowed;
      // An account that did not have this key yet learns it from the message
      // that named it, so the next one matches by itself.
      if (match.account == null && r.last4.isNotEmpty) {
        final int known = data.accounts.indexWhere(
          (Account a) => a.id == accountId,
        );
        if (known >= 0 && !data.accounts[known].keys.contains(r.last4)) {
          data.accounts[known] = data.accounts[known].withKey(r.last4);
        }
      }
      int at = data.accounts.indexWhere((Account a) => a.id == accountId);
      // Written, not queued, when the message is money that moved but names no
      // account this ledger knows. He asked for the row, not for a queue: it
      // goes into the account the message names, or the sender's, or the first
      // one he has, and it carries a review mark so it is never silently filed.
      // The page still offers Link and add to give it the right account.
      // A match on a shared word - "الأهلي" - is a candidate, not an answer:
      // the row is written and marked, never filed as certain.
      bool forReview = match.weak;
      if (at < 0) {
        // No account was confirmed, so it gets no account. A row is never
        // filed into a balance he did not choose: a guessed account moves
        // money he never agreed to move, and he would only find out later.
        // The message waits in the queue that needs him, and he picks.
        final bool already = sms.held.any(
          (HeldSms h) => h.sender == m.address && h.body == m.body,
        );
        if (!already) {
          sms.held.add(
            HeldSms(
              id: 'h${m.date.millisecondsSinceEpoch}-${sms.held.length}',
              sender: m.address,
              body: m.body,
              at: m.date,
              reason: 'no account',
              amount: r.amount,
              currency: r.currency,
              merchant: r.merchant,
            ),
          );
          // The queue lives in the rules the profile carries: without this
          // mark the held message never reaches it and dies with the process.
          settingsChanged.add('automation');
          held++;
        }
        continue;
      }
      // The bank the message names has to be the bank the account belongs to.
      // A sender linked to the wrong account - QNB Egypt filed under a bank he
      // does not even have - is how a row lands on the wrong balance. Such a
      // row is written and marked, never filed as certain.
      final String namedBank = bank?.id ?? '';
      final String accountBank = _bankIdOfAccount(accountId);
      if (namedBank.isNotEmpty &&
          accountBank.isNotEmpty &&
          namedBank != accountBank) {
        forReview = true;
      }
      // An account is his, and its name is his. A message used to rename it
      // here - "a later message names the bank more fully" - and one wrong read
      // turned his QNB account into the National Bank of Egypt for good: the
      // bank an account belongs to is read from its name, so a renamed account
      // became a different bank everywhere. Nothing a message says renames an
      // account now; he changes it on the account itself.

      // The same transaction twice - the bank's SMS and the wallet's - is one
      // entry, and the count says how many messages it came from.
      final String dk = smsTxKey(r);
      // He cleared this message off the review list himself. Writing it again
      // would put the row he removed back on the screen, so the dismissal is
      // the last word - and it is counted, so a message that keeps arriving
      // and never lands is visible instead of silent.
      if (sms.dismissed.contains(dk)) {
        dismissedSeen++;
        continue;
      }
      final String? existingId = sms.written[dk];
      if (existingId != null &&
          data.entries.any((Entry e) => e.id == existingId)) {
        sms.collapsed[dk] = (sms.collapsed[dk] ?? 1) + 1;
        collapsed++;
        continue;
      }

      // A message that carries a date but no clock ("on 15/12/2026") is filed
      // on that day at the minute it arrived, not at midnight.
      final DateTime when = r.when == null
          ? m.date
          : DateTime(
              r.when!.year,
              r.when!.month,
              r.when!.day,
              m.date.hour,
              m.date.minute,
            );
      // The merchant the message actually named, or nothing. The bank that
      // wrote it is not a merchant: it has its own field, and a row titled
      // "QNB" told him nothing about where the money went.
      final String merchant = r.merchant;
      // A field the message did not confirm stays empty and the row carries a
      // review mark. An empty merchant is not a reason to drop money that
      // moved, and a guessed merchant is worse than a blank one - his words.
      // History is not news. A message older than the moment automation was
      // armed, read in a bulk pass over the inbox, is his import list's
      // business and is never written on its own. A message the phone hands
      // over as it arrives is news by definition and is not gated.
      // The gate is for a bulk read of the inbox, and only for that. A parked
      // message is one the phone handed over as it arrived, and it is news by
      // definition - but the guard did not know that, and because `armedAt` is
      // set to *now* on the first ingest of a fresh process, the message that
      // had just arrived was dated a few seconds before that line and dropped
      // without an error. That is the signature he photographed: one waiting,
      // none recorded, nothing red.
      if (fromInbox && !parked && !chosen && when.isBefore(sms.armedAt!))
        continue;
      final String dateStr =
          '${when.year.toString().padLeft(4, '0')}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}';
      // The ledger is the authority on what is already there, whatever shape
      // the row came in and whoever made it. The same day, the same amount, the
      // same direction and the same merchant is the same purchase: it is not
      // written a second time, and the automation remembers the row it found so
      // the next copy of that message collapses into it.
      final String ref = _smsRef(m.body);
      final String? refId = ref.isEmpty ? null : sms.refs[ref];
      final Entry? twin =
          refId != null && data.entries.any((Entry e) => e.id == refId)
          ? data.entries.firstWhere((Entry e) => e.id == refId)
          : data.entries.cast<Entry?>().firstWhere(
              (Entry? e) =>
                  e != null &&
                  e.date == dateStr &&
                  (e.amount - amount).abs() < 0.005 &&
                  e.type == (outgoing ? 'out' : 'in') &&
                  e.accountId == accountId &&
                  // Two rows are the same purchase when their merchants are
                  // compatible: equal, or one of them empty. A row he typed
                  // without a merchant meets the bank's message naming the shop
                  // and they are one purchase; two different shops are two.
                  (r.merchant.isEmpty ||
                      e.merchant.trim().isEmpty ||
                      e.merchant.trim().toLowerCase() ==
                          r.merchant.trim().toLowerCase()) &&
                  // Two messages that each carry a reference are only the same
                  // purchase when the references agree.
                  !(ref.isNotEmpty &&
                      (sms.refOf[e.id] ?? '').isNotEmpty &&
                      sms.refOf[e.id] != ref),
              orElse: () => null,
            );
      if (twin != null) {
        // The row he typed had no merchant and the message names one: the row
        // takes the name rather than staying anonymous.
        if (twin.merchant.trim().isEmpty && r.merchant.isNotEmpty) {
          final int at = data.entries.indexWhere((Entry e) => e.id == twin.id);
          if (at >= 0) {
            data.entries[at] = twin.copyWith(merchant: r.merchant);
          }
        }
        sms.written[dk] = twin.id;
        if (ref.isNotEmpty) {
          sms.refs[ref] = twin.id;
          sms.refOf[twin.id] = ref;
        }
        sms.collapsed[dk] = (sms.collapsed[dk] ?? 1) + 1;
        collapsed++;
        continue;
      }
      // A message that only reports the fee is that fee, not a transfer of its
      // own: it is written under the fee's own source so the transfer that
      // follows sees it and does not charge him twice.
      final bool feeOnly = MoneyStore.isInstaPayMessage(m.body) &&
          !r.isTransfer &&
          RegExp(
            r'\b(?:fee|fees|commission)\b|رسوم|عمولة',
            caseSensitive: false,
          ).hasMatch(m.body);
      // The other end of the movement, when it is one of his own accounts. A
      // beneficiary name or a wallet number is not: that is money spent.
      final String? ownEndId = r.isTransfer
          ? ownAccountNamed(m.body, accountId)
          : null;
      final bool ownEnd = ownEndId != null && ownEndId != accountId;
      final String rowCategory = smsCategoryFor(
        merchant,
        transfer: r.isTransfer || ownEnd,
        income: !outgoing && !r.isTransfer && !ownEnd,
        text: m.body,
        namedShop: r.merchant.isNotEmpty,
      );
      // A category that came from the fallback rather than from anything the
      // message said is a guess: the row is written so no money is lost, and
      // marked so it waits in the list he teaches from.
      final bool categoryGuessed = rowCategory.isNotEmpty &&
          (rowCategory == _categoryIdNamed('other', 'Other') ||
              rowCategory == _categoryIdNamed('other-income', 'Other income'));
      // The bank's row for a bill is the payment of it: it carries the bill's
      // id from the moment it is written, so the two mechanisms agree instead
      // of competing. Done here, at the write, and never in the mirror that
      // runs on load - that one marked his bills dirty, so saving a category
      // wrote his bills.
      String matchedBill = '';
      for (final Bill b in data.bills) {
        if (b.name.trim().toLowerCase() != merchant.trim().toLowerCase()) {
          continue;
        }
        if ((b.amount - amount).abs() > 0.005) continue;
        if (b.accountId.isNotEmpty &&
            accountId.isNotEmpty &&
            b.accountId != accountId) {
          continue;
        }
        matchedBill = b.id;
        break;
      }
      final Entry entry = Entry(
        id: nextEntryId(),
        date: dateStr,
        amount: amount,
        // A transfer only when the money landed in another account of his;
        // anything else is money out or money in. The table agrees: it holds
        // `(kind = 'xfer') = (to_account_id is not null)`, so a transfer with
        // one end is refused outright - which is how a 4,004 debit to a wallet
        // produced no row at all.
        type: ownEnd
            ? 'xfer'
            : (outgoing ? 'out' : 'in'),
        toAccountId: ownEnd ? ownEndId : '',
        accountId: accountId,
        merchant: merchant,
        // The message itself, so he can open the row and see where it came
        // from: the merchant is the parsed name, the description is the bank's
        // own words. He asked for this and it stays.
        description: m.body.trim(),
        // The PERIOD the row falls in, not the calendar month: with a cycle
        // that starts on the 25th, a purchase on 20 December belongs to the
        // period named November, and writing "2026-12" put it in a period the
        // Analysis sections never looked at.
        month: periodKeyOfDate(
          '${when.year.toString().padLeft(4, '0')}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}',
          data.settings.monthStart,
        ),
        time:
            '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}',
        categoryId: rowCategory,
        // A transfer with no other end of his is money out, and a message that
        // named no shop is still an expense. Marking either one for review is
        // asking him a question the app can answer itself: his rule is that an
        // unnamed beneficiary is spending, not a transfer to be placed.
        billId: feeOnly ? '' : matchedBill,
        source:
            feeOnly
                ? 'sms|fee|$dateStr|${amount.toStringAsFixed(2)}|$accountId'
                : 'sms|${forReview || unlinked || rowCategory.isEmpty || categoryGuessed ? 'review|' : ''}${m.address}|${m.date.toIso8601String()}',
      );
      data.entries.add(entry);
      noteNewRow('entries', '${entry.id}');
      // The flag travels in the rules, not in the row: the table's `source`
      // column takes only '' or 'sms', and a row whose source was refused is a
      // row that never reached the account at all.
      if (forReview || unlinked || rowCategory.isEmpty || categoryGuessed) {
        sms.review.add(entry.id);
        settingsChanged.add('automation');
      }
      sms.written[dk] = entry.id;
      if (ref.isNotEmpty) {
        sms.refs[ref] = entry.id;
        sms.refOf[entry.id] = ref;
      }
      sms.collapsed[dk] = sms.collapsed[dk] ?? 1;
      written++;
      // InstaPay's own fee. The bank's message carries the amount it moved and
      // nothing about the charge, so the account would show more money than the
      // bank does. One row, on the same account and day, named for what it is.
      // The switch is the account's, and it is off unless he turned it on: a
      // bank that prints the fee inside the amount (HSBC does) would otherwise
      // be charged for it twice. The message guard sits before the switch,
      // because a message that already names a fee has it in the amount.
      final Entry? feeRow = _addInstapayFeeRow(
        dateStr: dateStr,
        when: when,
        amount: amount,
        accountId: accountId,
        outgoing: outgoing,
        body: m.body,
      );
      if (DateTime.now().difference(m.date) <= fresh) {
        final Account wroteInto = data.accounts[at];
        justNow.add(
          Wrote(
            merchant: entry.merchant,
            amount: entry.amount,
            currency: wroteInto.currency,
            account: wroteInto.name,
            outgoing: entry.type != 'in',
          ),
        );
        // The fee is a row too. A notice that counted only the transfer said
        // "Recorded 1" over two rows, and he read the missing one as lost.
        if (feeRow != null) {
          justNow.add(
            Wrote(
              merchant: feeRow.merchant,
              amount: feeRow.amount,
              currency: wroteInto.currency,
              account: wroteInto.name,
              outgoing: feeRow.type != 'in',
            ),
          );
        }
      }
      if (src != null) {
        src.written = src.written + 1;
        src.lastSeen = m.date;
        if (r.currency.isNotEmpty) src.currency = r.currency;
      }
    }

    for (final Wrote w in justNow) {
      AutoNotice.queue(w, ar: uiLang == 'ar');
    }
    if (written + collapsed + held + newAccounts.length > 0) {
      await persist();
    } else {
      notifyListeners();
    }
    return SmsIngestReport(
      written: written,
      collapsed: collapsed,
      held: held,
      dismissed: dismissedSeen,
      newAccounts: newAccounts,
      renamed: renamed,
    );
  }

  /// Writes a held message from what he filled in, and remembers the direction
  /// for this sender if that is what was missing, so the same shape next time
  /// does not come back to him.
  /// Stops the app reading one sender, and clears what it was holding for it.
  Future<int> ignoreSender(String sender) async {
    final String key = senderKey(sender);
    final int dropped = sms.held
        .where((HeldSms h) => senderKey(h.sender) == key)
        .length;
    sms.held.removeWhere((HeldSms h) => senderKey(h.sender) == key);
    SmsSource? src = sms.forSender(key);
    if (src == null) {
      src = SmsSource(sender: key, accountId: '', name: sender);
      sms.sources.add(src);
    }
    src.ignored = true;
    await persist();
    notifyListeners();
    return dropped;
  }

  /// The bank by id, if it is still there.
  AutoBank? bankFor(String id) {
    for (final AutoBank b in auto.banks) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Accepting a stranger's sender in one step: the entry, the sender link, the
  /// bank's sender list and the taught rule, all from the one sheet.
  /// Accepting a stranger's sender in one step: every held message from that
  /// sender is written, the sender is linked to the account he chose, the bank
  /// learns the sender, and the direction he chose is remembered for the next
  /// one. The message he tapped is only the way in - the point is that the rest
  /// of that sender's messages stop waiting.
  Future<int> linkHeld(
    String heldId, {
    required bool outgoing,
    required String accountId,
    required String bankId,
  }) async {
    final int i = sms.held.indexWhere((HeldSms h) => h.id == heldId);
    if (i < 0) return 0;
    final HeldSms first = sms.held[i];
    final String key = senderKey(first.sender);
    final List<HeldSms> same = sms.held
        .where((HeldSms h) => senderKey(h.sender) == key)
        .toList();
    await teachHeld(
      first.id,
      amount: first.amount,
      outgoing: outgoing,
      accountId: accountId,
    );
    final SmsSource? src = sms.forSender(key);
    src?.learnedOutgoing = outgoing;
    int written = 0;
    for (final HeldSms h in same) {
      if (h.id == first.id) continue;
      if (h.amount <= 0) continue;
      final DateTime at = h.at;
      final Entry made = Entry(
        id: nextEntryId(),
        date:
            '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
        amount: h.amount,
        type: outgoing ? 'out' : 'in',
        accountId: accountId,
        merchant: h.merchant.isNotEmpty ? h.merchant : h.sender,
        description: '',
        month: periodKeyOfDate(
          '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
          data.settings.monthStart,
        ),
        time:
            '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
      );
      data.entries.add(made);
      noteNewRow('entries', '${made.id}');
      sms.held.removeWhere((HeldSms x) => x.id == h.id);
      written++;
    }
    final AutoBank? bank = bankFor(bankId);
    if (bank != null) {
      if (bank.accountId.isEmpty) bank.accountId = accountId;
      if (!bank.accepts(first.sender)) bank.senders.add(first.sender);
    }
    await persist();
    notifyListeners();
    return written + 1;
  }

  Future<void> teachHeld(
    String id, {
    required double amount,
    required bool outgoing,
    required String accountId,
    String merchant = '',
    DateTime? when,
  }) async {
    final int i = sms.held.indexWhere((HeldSms h) => h.id == id);
    if (i < 0) return;
    final HeldSms h = sms.held.removeAt(i);
    final DateTime at = when ?? h.at;
    final Entry entry = Entry(
      id: nextEntryId(),
      date:
          '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
      amount: amount,
      type: outgoing ? 'out' : 'in',
      accountId: accountId,
      merchant: merchant.trim().isNotEmpty ? merchant.trim() : h.sender,
      description: '',
      month: periodKeyOfDate(
        '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
        data.settings.monthStart,
      ),
      time:
          '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
    );
    data.entries.add(entry);
    noteNewRow('entries', '${entry.id}');
    sms.written['taught:${h.id}'] = entry.id;
    // Teaching a message also links its sender to the account he chose: that is
    // the "Link and add" the page offers, and it is why the next message from
    // the same sender is read without asking again.
    final String key = senderKey(h.sender);
    SmsSource? src = sms.forSender(key);
    if (src == null) {
      src = SmsSource(sender: key, accountId: accountId, name: h.sender);
      sms.sources.add(src);
    }
    src.accountId = accountId;
    if (h.reason == 'no direction') src.learnedOutgoing = outgoing;
    // The bank that claims it learns the sender too, so the page shows it on
    // the bank card rather than only in the sender list.
    final AutoBank? bank = auto.forMessage(h.sender, h.body);
    if (bank != null) {
      if (!bank.accepts(h.sender)) bank.senders.add(h.sender);
      if (bank.accountId.isEmpty) bank.accountId = accountId;
      // The rule is the part that generalises: the words with the numbers
      // folded out, and the direction he chose.
      final String label = h.body.length > 40
          ? '${h.body.substring(0, 40)}…'
          : h.body;
      auto.learn(
        bank.id,
        AutoRule(
          text: ruleShape(h.body),
          dir: outgoing ? -1 : 1,
          en: label,
          ar: label,
        ),
      );
    }
    await persist();
  }

  /// Forgets a held message without writing anything, for one he does not want
  /// in the ledger at all.
  Future<void> dismissHeld(String id) async {
    sms.held.removeWhere((HeldSms h) => h.id == id);
    await persist();
  }

  Future<void> deleteBill(String id) async {
    noteRemoval('bills', id);
    data.bills.removeWhere((Bill b) => b.id == id);
    notifyListeners();
    await persist();
    await syncBillReminders();
  }

  /// The entries that paid [bill] in [month]. The bill id on the entry is what
  /// this client writes and reads first; a payment that only matches by
  /// merchant still counts, because the web app may drop an id it does not
  /// know. Matching by merchant alone is safe because two bills may not share
  /// a name.
  List<Entry> billPayments(Bill bill, String month) {
    final String name = bill.name.trim().toLowerCase();
    final int start = data.settings.monthStart;
    return data.entries.where((Entry e) {
      if (e.type != 'out') return false;
      // The period a payment belongs to is the period its DATE falls in, not
      // the calendar month it is dated. With a month that starts on the 25th,
      // a payment on 1 December belongs to 25 Nov - 24 Dec, and reading its
      // calendar month credited it to 25 Dec - 24 Jan: the bill then showed
      // unpaid in the cycle it was paid in and paid in the next one.
      if (periodKeyOfDate(e.date, start) != month) return false;
      if (e.billId.isNotEmpty) return e.billId == bill.id;
      // A payment that came back from the web app with our id stripped is
      // matched by its date, which is all it has left.
      if (periodKeyOfDate(e.date, start) != month) return false;
      // The fallback, for a payment that came back from the web app with our
      // id stripped: it has to agree on the name, the money and the account.
      // A manual expense at a shop that happens to share a bill's name is
      // otherwise a false paid mark, which is the one error this screen must
      // not make.
      if (name.isEmpty || e.merchant.trim().toLowerCase() != name) return false;
      if ((e.amount - bill.amount).abs() > 0.005) return false;
      // The money has to be the bill's money. A 60 pound expense at a shop
      // called iCloud is not a payment of a 60 dollar bill, and marking it paid
      // is the one error this screen must not make.
      if (data.currencyOfAccount(e.accountId) != data.currencyOfBill(bill)) {
        return false;
      }
      if (bill.accountId.isNotEmpty &&
          e.accountId.isNotEmpty &&
          e.accountId != bill.accountId)
        return false;
      return true;
    }).toList();
  }

  /// A bill is paid for a month when a transaction paid it. There is no second
  /// answer, which is why the paid list on the bill is written from this and
  /// never read for it.
  bool isBillPaid(Bill bill, String month) {
    // A transaction is the first answer, and the period it settles is the one
    // its date falls in. A bill paid EARLY is the case that answer misses: he
    // paid January's rent on 22 December from the page showing 25 Dec - 24 Jan,
    // the money moved in the November cycle, and the page he paid from kept
    // saying "Upcoming" over a transaction that was already in Activity. So a
    // payment also settles the period the row says it settled - written when he
    // pays - and that mark is kept only while the payment behind it exists.
    if (billPayments(bill, month).isNotEmpty) return true;
    if (bill.paidMonths.contains('$month$handMark')) return true;
    return bill.paidMonths.contains(month);
  }

  /// Payments that name a bill which no longer exists, so the screen can name
  /// them instead of letting them disappear.
  List<Entry> orphanPayments(String month) => data.entries.where((Entry e) {
    if (e.type != 'out' ||
        periodKeyOfDate(e.date, data.settings.monthStart) != month ||
        e.billId.isEmpty) {
      return false;
    }
    return !data.bills.any((Bill b) => b.id == e.billId);
  }).toList();

  /// The expense category a name points at, so a bill called Rent or Internet
  /// finds its own row without anyone choosing. Empty when nothing matches: an
  /// entry with no category is honest, a wrong one is not.
  /// The site's own merchant lexicon, word for word, so a bank message lands
  /// in the category it would land in on the web: Carrefour is groceries, Uber
  /// is taxi, Talabat is delivery, without him saying so.
  /// A shop's name to the category it belongs to, matched as whole words.
  ///
  /// The names are what the banks and the wallets actually print, in both
  /// scripts. A name is matched whole - "مترو ماركت" and "metro" are names,
  /// "metropolitan" is not - because a word cut out of a longer run is how
  /// "qnb" was once read as another bank.
  static const Map<String, List<String>> kSmsMerchants = <String, List<String>>{
    'groceries': <String>[
      'بقاله', 'بقالة', 'سوبر ماركت', 'سوبرماركت', 'هايبر', 'هايبر ماركت',
      'كارفور', 'خضار', 'فاكهه', 'فاكهة', 'سبينيس', 'اسبينيس', 'مترو',
      'مترو ماركت', 'عطار', 'سعودي', 'سعودي ماركت', 'فريش فودز', 'جورميه',
      'groceries', 'grocery', 'supermarket', 'hypermarket', 'carrefour',
      'spinneys', 'metro', 'seoudi', 'fresh foods', 'gourmet', 'lulu',
      'kheir', 'خير',
    ],
    'restaurants': <String>[
      'مطعم', 'عشاء', 'غدا', 'غداء', 'فطار', 'فطور', 'اكل بره', 'كشري',
      'بيتزا', 'برجر', 'restaurant', 'lunch', 'dinner', 'breakfast', 'pizza',
      'burger', 'kfc', 'mcdonald', 'بافلو', 'buffalo',
    ],
    'delivery': <String>[
      'طلبات', 'دليفري', 'ديليفري', 'توصيل اكل', 'أوت لوك', 'اوت لوك',
      'إلفوود', 'الفود', 'delivery', 'talabat', 'elmenus', 'otlob',
      'elfood', 'المنيوز',
    ],
    'coffee': <String>[
      'قهوه', 'قهوة', 'كافيه', 'ستاربكس', 'كوفي', 'نسكافيه', 'coffee',
      'cafe', 'starbucks', 'costa', 'كاستا',
    ],
    'fuel': <String>[
      'بنزين', 'سولار', 'وقود', 'محطة', 'fuel', 'petrol', 'gasoline',
      'shell', 'شل', 'توتال', 'total', 'موبيل', 'mobil', 'wataniya',
      'وطنية', 'تعاون', 'taawen',
    ],
    'taxi': <String>[
      'اوبر', 'أوبر', 'تاكسي', 'كريم', 'سويفل', 'انديرايف', 'اندرايف',
      'مشوار', 'uber', 'taxi', 'careem', 'swvl', 'indrive',
    ],
    'pharmacy': <String>[
      'صيدليه', 'صيدلية', 'دوا', 'ادويه', 'أدوية', 'pharmacy', 'medicine',
      'صيدليات', 'العزبي', 'el ezaby', 'seif', 'سيف',
    ],
    'doctor': <String>['دكتور', 'طبيب', 'كشف', 'عياده', 'عيادة', 'doctor', 'clinic'],
    'electricity': <String>['كهربا', 'كهرباء', 'electric'],
    'water': <String>['مياه', 'ميه الشرب', 'water bill'],
    'internet': <String>['انترنت', 'إنترنت', 'النت', 'راوتر', 'internet', 'wifi', 'we', 'te data'],
    'mobile': <String>[
      'رصيد', 'فودافون', 'اورنج', 'أورنج', 'اتصالات', 'موبايل', 'mobile',
      'vodafone', 'orange', 'etisalat',
    ],
    'rent': <String>['ايجار', 'إيجار', 'rent'],
    'gym': <String>['جيم', 'نادي', 'gym'],
    'shopping': <String>[
      'ناينتي', 'ناينتى', 'أمازون', 'امازون', 'نون', 'noon', 'amazon',
      'jumia', 'جوميا', 'ديكاتلون', 'decathlon', 'ايكيا', 'ikea', 'زارا',
      'zara', 'اتش اند ام', 'h&m',
    ],
  };

  /// The category a merchant belongs to, read from its name the way the site
  /// reads it. Falls back to a category whose own name is the merchant.
  String smsCategory(String merchant) {
    final String m = merchant.trim();
    if (m.isEmpty) return '';
    for (final MapEntry<String, List<String>> e in kSmsMerchants.entries) {
      for (final String word in e.value) {
        if (!_wholeWord(m, word)) continue;
        // The category has to exist on his tree. A name the tree does not have
        // leaves the field empty and the row marked, which is the truth; an id
        // the app invented would point at nothing.
        return categoryForName(e.key);
      }
    }
    return categoryForName(m);
  }

  /// [word] inside [text] as a whole word, with any spacing between its parts.
  /// Never a fragment of a longer run: "metro" is not "metropolitan", and
  /// "qnb" is not "qnbegypt" when the id itself is the thing being read.
  static bool _wholeWord(String text, String word) {
    final String body = word
        .trim()
        .split(RegExp(r'\s+'))
        .map(RegExp.escape)
        .join(r'\s+');
    if (body.isEmpty) return false;
    return RegExp(
      '(^|[^\\p{L}\\p{N}])$body([^\\p{L}\\p{N}]|\$)',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(text);
  }

  /// InstaPay's fee: the bank writes the amount it moved and charges the fee
  /// separately, so the message never carries it and the balance would not
  /// match the bank without it. His own numbers: never less than 0.50 and
  /// never more than 20 pounds. The rate between those two ends is the one
  /// number he has not stated; 0.4% is what makes his two examples land -
  /// 70 pounds goes to the floor, 5000 to the ceiling.
  /// The rate, from his own numbers: 0.1% of the amount, never less than 0.50
  /// and never more than 20 pounds. One place, so a change is one line.
  static double instapayFeeRate = 0.001;

  /// The fee on an InstaPay transfer: his floor and ceiling, and the rate above.
  /// Zero when the rate is not known yet, and zero is "no fee row".
  static double instapayFee(double amount, {double? rate}) {
    final double r = rate ?? instapayFeeRate;
    if (amount <= 0 || r <= 0) return 0;
    final double raw = amount * r;
    final double clamped = raw < 0.5 ? 0.5 : (raw > 20 ? 20 : raw);
    return (clamped * 100).roundToDouble() / 100;
  }

  /// Whether the message already carries the fee in its own amount: it names a
  /// fee and the figure is not a round one. "70.50 and a fee of 0.50" is one
  /// message that already accounts for the charge, and adding a second fee to
  /// it would take money he never paid.
  static bool messageCarriesFee(String body, double amount) {
    final bool names = RegExp(
      r'\b(?:fee|fees|charge|charges|commission)\b|رسوم|عمولة|مصاريف',
      caseSensitive: false,
    ).hasMatch(body);
    if (!names) return false;
    final double frac = amount - amount.floorToDouble();
    return frac > 0.0001;
  }

  /// Whether this message is an InstaPay one: the wallet writes its name, and
  /// the banks that route through it write IPN.
  static bool isInstaPayMessage(String body) {
    // His words: "IPN transfer" or "تحويل لحظي", in either script. The word
    // instapay itself need not appear.
    final String ipn = RegExp.escape('ipn');
    final String transfer = RegExp.escape('transfer');
    // The word between the two is the bank's: HSBC writes "IPN outward
    // transfer" and "IPN inward transfer", and the two-words-in-a-row rule
    // read those as something else, so the transfer landed and its fee did
    // not. Up to two words between them, in either direction.
    if (RegExp(
      '(^|[^\\p{L}\\p{N}])$ipn\\s+(?:[\\p{L}]+\\s+){0,2}$transfer([^\\p{L}\\p{N}]|\$)',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(body)) {
      return true;
    }
    return RegExp(
      r'\binstapay\b|إنستا\s*باي|انستا\s*باي|انستاباي|تحويل\s+لحظي|تحويل\s+لحظى',
      caseSensitive: false,
    ).hasMatch(body);
  }

  /// The category his own entries point at for this merchant: most used, and
  /// on a tie the most recent. Nothing is guessed for a merchant he has never
  /// used - no history means no answer, and the field stays empty.
  ///
  /// The same rule the entry screen has always used, so a row the automation
  /// writes is filed the way he would have filed it himself.
  String categoryFromHistory(String merchant) {
    final String key = merchant.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    if (key.isEmpty) return '';
    final Map<String, int> counts = <String, int>{};
    final Map<String, String> latest = <String, String>{};
    for (final Entry e in data.entries) {
      if (e.categoryId.isEmpty) continue;
      if (e.merchant.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') !=
          key)
        continue;
      counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
      final String stamp = '${e.date} ${e.time}';
      if ((latest[e.categoryId] ?? '').compareTo(stamp) < 0) {
        latest[e.categoryId] = stamp;
      }
    }
    if (counts.isEmpty) return '';
    String best = counts.keys.first;
    for (final String id in counts.keys) {
      final int a = counts[id]!;
      final int b = counts[best]!;
      if (a > b ||
          (a == b && (latest[id] ?? '').compareTo(latest[best] ?? '') > 0)) {
        best = id;
      }
    }
    return best;
  }

  /// Where a message's row is filed: his own history for that merchant first,
  /// then the app's merchant lexicon. Empty when neither knows, and an empty
  /// category is written as empty and marked for review, never filled with a
  /// guess.
  String smsCategoryFor(
    String merchant, {
    bool transfer = false,
    bool income = false,
    String text = '',
    // Whether the message named a shop. The merchant field falls back to the
    // bank's name when the reader found none, and a bank is not a shop: that
    // fallback would have filed every unnamed message under Shopping.
    bool namedShop = false,
  }) {
    // A transfer is a transfer whatever the message also mentions: "IPN
    // transfer" names the kind of movement, and a merchant read out of the same
    // sentence cannot outrank it. His words: التحويل بيتغلب على التاجر.
    if (transfer) {
      final String t = categoryForName('Transfer');
      if (t.isNotEmpty) return t;
      // A tree without a Transfer category is still a tree: fall through to the
      // defaults rather than hand back an empty one and write a naked row.
    }
    final String fromHistory = categoryFromHistory(merchant);
    if (fromHistory.isNotEmpty) return fromHistory;
    if (merchant.trim().isNotEmpty) {
      final String known = smsCategory(merchant);
      if (known.isNotEmpty) return known;
    }
    // The message's own words, not only the name the reader pulled out of it.
    // A shop it could not name is still named in the bank's sentence, and a
    // first-ever merchant has to land categorised rather than empty.
    if (text.trim().isNotEmpty) {
      final String fromText = smsCategory(text);
      if (fromText.isNotEmpty) return fromText;
      // His own tree, by its own names: the longest match wins, so "Home
      // supplies" beats "Home".
      final List<Category> named = data.categories
          .where(
            (Category c) =>
                !isIncomeId(c.id) &&
                !isIncomeId(c.group) &&
                c.en.trim().length >= 4,
          )
          .toList()
        ..sort((Category a, Category b) => b.en.length.compareTo(a.en.length));
      for (final Category c in named) {
        if (_wholeWord(text, c.en)) return c.id;
        final String ar = c.ar.trim();
        if (ar.length >= 3 && text.contains(ar)) return c.id;
      }
    }
    // Automation obeys the same rule as the entry page: nothing is written
    // without a category. An entry he types is refused without one, so a
    // message that named nothing must still land in the right kind of home
    // rather than in the ledger naked.
    if (income) {
      final String words = merchant.toLowerCase();
      if (words.contains('salary') ||
          words.contains('مرتب') ||
          words.contains('راتب')) {
        final String salary = _categoryIdNamed('salary', 'Salary');
        if (salary.isNotEmpty) return salary;
      }
      final String otherIncome = _categoryIdNamed('other-income', 'Other income');
      if (otherIncome.isNotEmpty) return otherIncome;
      for (final Category c in data.categories) {
        if (isIncomeId(c.group)) return c.id;
      }
      return '';
    }
    // A shop with a name is not "Other". "Other" says the app knows nothing
    // about where the money went, and here it knows the shop and only failed to
    // match it - Shopping is the honest bucket for that, and it is a category
    // his tree already has. Applies to a row being written now: nothing already
    // in his ledger is reclassified.
    if (namedShop) {
      final String shopping = categoryForName('Shopping');
      if (shopping.isNotEmpty) return shopping;
    }
    return _categoryIdNamed('other', 'Other');
  }

  /// The account of his that a message names as the other end, or null.
  ///
  /// A movement is only a transfer when the money lands in another account he
  /// owns. An "IPN outward transfer" to a wallet number, or to a person's name,
  /// is money spent: it has to be an expense, or it never appears in his
  /// spending at all. The bank's message names the other end, so the other end
  /// is matched against his own accounts three ways:
  ///
  ///  * the account's name, as a whole word: "to QNB", "CIB 4821";
  ///  * the last digits of its number, from the keys he keeps on it: "to 4821";
  ///  * nothing else. A beneficiary name is not one of his accounts even when
  ///    it is his own name written out - a name on a message says who was
  ///    paid, and the app would have to guess which account received it, which
  ///    is how a row labelled "HSBC to HSBC" was born.
  ///
  /// Null - the case for every message whose other end is a person or a wallet
  /// number - means expense. The caller decides nothing on its own.
  String? ownAccountNamed(String body, String fromAccountId) {
    final String text = body.toLowerCase();
    final List<String> digits = RegExp(r'\d{4,}')
        .allMatches(text)
        .map((RegExpMatch m) => m.group(0)!)
        .toList();
    for (final Account a in data.accounts) {
      if (a.id == fromAccountId) continue;
      final String name = a.name.trim().toLowerCase();
      if (name.length >= 2 && _wholeWord(text, name)) return a.id;
      for (final String key in a.keys) {
        final String k = key.trim();
        if (k.length < 4) continue;
        if (digits.any((String d) => d.endsWith(k) || k.endsWith(d))) {
          return a.id;
        }
      }
    }
    return null;
  }

  /// The fee row an InstaPay transfer carries, when the account wants one.
  ///
  /// One function, called by the reader and by the import, because a second
  /// copy of this rule is how an imported transfer landed without the fee that
  /// the same message gets when it arrives on its own.
  Entry? _addInstapayFeeRow({
    required String dateStr,
    required DateTime when,
    required double amount,
    required String accountId,
    required bool outgoing,
    required String body,
  }) {
    // A fee is charged for sending, and for sending anywhere: whether the money
    // went to another account of his or to someone else's, the bank took it.
    // Money that arrived cost him nothing.
    if (!outgoing) return null;
    final int at = data.accounts.indexWhere(
      (Account a) => a.id == accountId,
    );
    if (at < 0) return null;
    if (!data.accounts[at].addInstapayFee) return null;
    // A message that already names a fee has it inside the amount: charging
    // again would take the money twice.
    if (MoneyStore.messageCarriesFee(body, amount)) return null;
    if (!MoneyStore.isInstaPayMessage(body)) return null;
    final double fee = MoneyStore.instapayFee(amount);
    if (fee <= 0) return null;
    final String feeSource =
        'sms|fee|$dateStr|${amount.toStringAsFixed(2)}|$accountId';
    // The guard used to be "a fee row on the same day, on the same account, for
    // the same amount", and every small transfer costs the floor - so the first
    // 0.50 fee of the day swallowed the fee of every later transfer: three
    // transfers, one fee. A fee belongs to the message that carried it, and the
    // message is in the row's own description.
    final bool already = data.entries.any((Entry e) {
      if (e.date != dateStr || e.accountId != accountId) return false;
      if ((e.amount - fee).abs() >= 0.01) return false;
      // This very message's fee, written a moment ago.
      if (e.description.trim() == body.trim()) return true;
      // Or the bank's own fee message for it, which names what it is for.
      return RegExp(
        r'\b(?:fee|fees|charge|charges|commission)\b|رسوم|عمولة',
        caseSensitive: false,
      ).hasMatch(e.description);
    });
    if (already) return null;
    final Entry feeRow = Entry(
      id: nextEntryId(),
      date: dateStr,
      amount: fee,
      type: 'out',
      accountId: accountId,
      merchant: 'InstaPay fee',
      description: body.trim(),
      month: periodKeyOfDate(
        '${when.year.toString().padLeft(4, '0')}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}',
        data.settings.monthStart,
      ),
      time:
          '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}',
      categoryId: _feeCategory(),
      source: feeSource,
    );
    data.entries.add(feeRow);
    noteNewRow('entries', '${feeRow.id}');
    sms.written['fee|${feeRow.id}'] = feeRow.id;
    return feeRow;
  }

  /// The category a bank fee belongs in: his own if the tree has it, otherwise
  /// the same fallback every other automation row uses.
  String _feeCategory() {
    final String fees = categoryForName('fees');
    if (fees.isNotEmpty) return fees;
    final String other = categoryForName('Fees');
    if (other.isNotEmpty) return other;
    return _categoryIdNamed('other', 'Other');
  }

  /// A category by its own id, then by its name. Both, because an account made
  /// from the seed carries the ids and one he edited may only carry the names.
  String _categoryIdNamed(String id, String name) {
    for (final Category c in data.categories) {
      if (c.id == id) return c.id;
    }
    for (final Category c in data.categories) {
      if (c.en.toLowerCase() == name.toLowerCase()) return c.id;
    }
    return '';
  }

  String categoryForName(String name) {
    final String n = name.trim().toLowerCase();
    if (n.isEmpty) return '';
    bool expense(Category c) =>
        !isIncomeId(c.id) && !isIncomeId(c.group);
    for (final Category c in data.categories) {
      if (!expense(c)) continue;
      if (c.id.toLowerCase() == n ||
          c.en.toLowerCase() == n ||
          c.ar.trim() == name.trim())
        return c.id;
    }
    for (final Category c in data.categories) {
      if (!expense(c) || c.en.length < 4) continue;
      if (n.contains(c.en.toLowerCase())) return c.id;
    }
    return '';
  }

  /// Records the payment for [bill] as one ordinary entry, written the way the
  /// entry page writes one. The bill's paid state follows from this entry.
  /// Pays one month of a bill, and returns the entry it wrote - or null when it
  /// refused, which happens when the account is in another currency than the
  /// bill's.
  Future<Entry?> payBill(
    Bill bill, {
    required String accountId,
    required double amount,
    required String date,
    String month = '',
  }) async {
    // A bill's amount is a number with no currency of its own: the account it
    // is filed against is what makes it pounds or dollars. Paying it from an
    // account in another currency writes one currency's figure into another
    // currency's balance, which is how a 500 pound bill once took a dollar
    // account to -400.
    final String want = data.currencyOfBill(bill);
    if (data.currencyOfAccount(accountId) != want) {
      showToast(
        MoneyStrings(uiLang)
            .payCurrencyMismatch(currencyLabel(want, uiLang == 'ar')),
      );
      return null;
    }
    final String merchant = bill.name.trim();
    // The bill's own category, which is the whole point: a bill knows what it
    // is for. A bill made before bills carried one falls back to the category
    // his own payments for this merchant used, then to a category named after
    // the bill. It never falls back to "the first category in the list": that
    // is how a rent payment was filed under Food with the restaurant icon.
    String cat = bill.categoryId;
    if (cat.isEmpty) {
      for (final Entry e in data.entries) {
        if (e.type == 'out' &&
            e.merchant.trim().toLowerCase() == merchant.toLowerCase() &&
            e.categoryId.isNotEmpty) {
          cat = e.categoryId;
          break;
        }
      }
    }
    if (cat.isEmpty) cat = categoryForName(merchant);
    final DateTime n = DateTime.now();
    // A payment is dated the day it is paid. Marking a bill paid used to write
    // the expense on whatever date the sheet carried - often the first of a
    // month that had already passed - so a past day's balance moved while he
    // watched, and today's moved with it. The bill keeps its own due date; the
    // money moves on the day he says it moved.
    final String today =
        '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    // The date he gives is the date the money moved, past or not: a payment
    // he is recording on the 22nd must settle the cycle the 22nd falls in, and
    // moving it to today put it in the next one. With no date at all, it is
    // today.
    final String paidOn = date.isEmpty ? today : date;
    final Entry entry = Entry(
      id: nextEntryId(),
      date: paidOn,
      amount: amount,
      type: 'out',
      categoryId: cat,
      accountId: accountId,
      merchant: merchant,
      // The period this payment settles: the one he was looking at when he
      // paid, or - for a caller that names none - the period the money moved
      // in. Not the calendar month: with a cycle that starts on the 25th a
      // payment on 22 December belongs to 25 Nov - 24 Dec, and writing "2026-12"
      // put it in a period the bill was not due in.
      month: month.isNotEmpty
          ? month
          : periodKeyOfDate(paidOn, data.settings.monthStart),
      time:
          '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
      billId: bill.id,
    );
    if (!await upsertEntry(entry)) return null;
    return entry;
  }

  /// Pay marks the bill paid for the period he is looking at, and writes no
  /// transaction: the automation records the bank's own message, and a second
  /// row from this button recorded the same rent twice.
  Future<void> markBillPaid(Bill bill, String month) async {
    final int i = data.bills.indexWhere((Bill b) => b.id == bill.id);
    if (i < 0 || month.isEmpty) return;
    final String mark = '$month$handMark';
    final List<String> marks = <String>[
      for (final String m in data.bills[i].paidMonths)
        if (m != month && m != mark) m,
      mark,
    ];
    data.bills[i] = data.bills[i].copyWith(paidMonths: marks);
    _mirrorPaidMarks();
    _engineWritePeriod(bill.id, month, removed: false);
    notifyListeners();
    await persist();
    await syncBillReminders();
  }

  /// Un-paying is deleting the transaction, so the screen asks first and names
  /// the entry it is about to remove.
  Future<void> unpayBill(Bill bill, String month) async {
    // His own mark goes with it, or the bill would stay paid with nothing
    // behind it and no way back.
    final int at = data.bills.indexWhere((Bill b) => b.id == bill.id);
    if (at >= 0 && data.bills[at].paidMonths.contains('$month$handMark')) {
      data.bills[at] = data.bills[at].copyWith(
        paidMonths: <String>[
          for (final String m in data.bills[at].paidMonths)
            if (m != '$month$handMark') m,
        ],
      );
      _engineWritePeriod(bill.id, month, removed: true);
    }
    final Set<String> ids = billPayments(
      bill,
      month,
    ).map((Entry e) => e.id).toSet();
    for (final String id in ids) {
      noteRemoval('entries', '$id');
    }
    data.entries.removeWhere((Entry e) => ids.contains(e.id));
    notifyListeners();
    await persist();
    await syncBillReminders();
    await syncBillReminders();
  }

  /// A period he marked paid himself, with no transaction behind it.
  ///
  /// Pay no longer writes a transaction: the bank message does, and a second
  /// row for the same rent was two records of one payment. But a bill paid in
  /// cash has no bank message at all, so his word has to be storable on its own
  /// - and it has to be distinguishable from a stale flag, which the mirror
  /// below drops. The suffix is that difference, and it costs no column.
  static const String handMark = '#hand';

  /// The paid list on each bill is a mirror of the entries, recomputed on every
  /// save so the web app never reads a stale flag. A month marked paid with no
  /// payment behind it is dropped - unless he marked it himself, which is his
  /// word and not a stale flag.
  void _mirrorPaidMarks() {
    int cleared = 0;
    for (int i = 0; i < data.bills.length; i++) {
      final Bill b = data.bills[i];
      final String name = b.name.trim().toLowerCase();
      final Set<String> backed = <String>{};
      for (final Entry e in data.entries) {
        if (e.type != 'out') continue;
        // The period a payment settles is the period its DATE falls in: the
        // column beside it was written as a calendar month by older builds and
        // by the entry form, and trusting it put a payment in a cycle the bill
        // was not even due in.
        final String period = periodKeyOfDate(
          e.date,
          data.settings.monthStart,
        );
        if (e.billId.isNotEmpty) {
          if (e.billId == b.id && period.isNotEmpty) backed.add(period);
        } else if (name.isNotEmpty &&
            e.merchant.trim().toLowerCase() == name &&
            period.isNotEmpty) {
          backed.add(period);
        }
      }
      final List<String> next = <String>{
        ...backed,
        // His own marks survive the mirror: a bill he paid in cash never had a
        // transaction and never will.
        for (final String m in b.paidMonths)
          if (m.endsWith(handMark)) m,
      }.toList()..sort();
      final bool same =
          next.length == b.paidMonths.length &&
          next.every(b.paidMonths.contains);
      if (same) continue;
      for (final String m in b.paidMonths) {
        if (!backed.contains(m)) cleared++;
      }
      data.bills[i] = b.copyWith(paidMonths: next);
    }
    if (cleared > 0 && !_paidMarksReported) clearedPaidMarks += cleared;
  }

  Future<void> setBillState(
    String id, {
    required bool paused,
    required String skippedMonth,
  }) async {
    final int i = data.bills.indexWhere((Bill b) => b.id == id);
    if (i < 0) return;
    // copyWith, not a rebuilt Bill: the rebuild dropped the bill's own range
    // and category, so pausing a bill quietly ended its window.
    data.bills[i] = data.bills[i].copyWith(
      paused: paused,
      skippedMonth: skippedMonth,
    );
    noteEdit('bills', id);
    notifyListeners();
    await persist();
    await syncBillReminders();
  }

  String nextBillId() => newId();

  dynamic _decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  /// The approved tree as categories: each main category with no parent, and
  /// every sub-category naming its parent.
  static List<Category> treeCategories() => <Category>[
    for (final CatSeed seed in kCategoryTree)
      Category(
        id: seed.id,
        en: seed.en,
        ar: seed.ar,
        group: seed.parent,
        icon: seed.icon,
      ),
  ];

  /// Old installs carry the five flat categories, and anything he made himself
  /// carries no parent. Both are moved onto the tree in place: his entries,
  /// budgets and bills keep their numbers, only the category id they point at
  /// changes. Idempotent, because the app is installed over the top of what is
  /// already on the phone.
  static bool migrateToTree(MoneyData d) {
    final bool hasLegacy = d.categories.any(
      (Category c) => kLegacyCategoryMap.containsKey(c.id),
    );
    final bool hasTree = d.categories.any((Category c) => c.id == 'groceries');
    if (!hasLegacy && hasTree) {
      // Already on the tree. Only orphan categories (no parent, not a main one)
      // can still need a home.
      bool fixed = false;
      for (int i = 0; i < d.categories.length; i++) {
        final Category c = d.categories[i];
        if (c.isMain || isIncomeId(c.id)) continue;
        if (d.categories.any((Category p) => p.id == c.group)) continue;
        d.categories[i] = Category(
          id: c.id,
          en: c.en,
          ar: c.ar,
          group: kLegacyCustomParent,
          icon: c.icon.isNotEmpty ? c.icon : 'box',
        );
        fixed = true;
      }
      return fixed;
    }
    if (!hasLegacy && !hasTree) return false;

    final Map<String, String> map = kLegacyCategoryMap;
    final List<Category> kept = <Category>[];
    for (final Category c in d.categories) {
      final String? moved = map[c.id];
      if (moved != null) continue;
      // His own category keeps its name and its id; it just gains a parent.
      if (c.isMain && !isIncomeTree(c)) {
        kept.add(
          Category(
            id: c.id,
            en: c.en,
            ar: c.ar,
            group: kLegacyCustomParent,
            icon: c.icon.isNotEmpty ? c.icon : 'box',
          ),
        );
      } else {
        kept.add(c);
      }
    }
    final Set<String> ids = kept.map((Category c) => c.id).toSet();
    d.categories = <Category>[
      ...treeCategories(),
      for (final Category c in kept)
        if (!ids.contains(c.id) ||
            !kCategoryTree.any((CatSeed s) => s.id == c.id))
          c,
    ];
    for (int i = 0; i < d.entries.length; i++) {
      final String? moved = map[d.entries[i].categoryId];
      if (moved != null) d.entries[i] = d.entries[i].withCategory(moved);
    }
    final Map<String, double> budgets = <String, double>{};
    d.budgets.forEach(
      (String id, double v) =>
          budgets[map[id] ?? id] = (budgets[map[id] ?? id] ?? 0) + v,
    );
    d.budgets = budgets;
    return true;
  }

  /// Categories, in whichever shape the document holds them: this app's
  /// objects, or the web app's arrays. Reading only objects made a document
  /// whose categories are arrays yield nothing, and the app then fell back to
  /// its own tree - which is how a real set of categories disappeared.
  static List<Category> _categoriesOrTree(dynamic raw) {
    final List<Category> got = <Category>[];
    if (raw is List) {
      for (final dynamic row in raw) {
        if (row is Map) {
          got.add(Category.fromJson(Map<String, dynamic>.from(row)));
        } else if (row is List) {
          final Category? c = Category.fromRow(row);
          if (c != null) got.add(c);
        }
      }
    }
    return got.isEmpty ? treeCategories() : got;
  }

  /// Reads one list of rows, whichever shape it is in.
  ///
  /// The web app stores its rows as arrays in the account document and this app
  /// stores objects. Reading only objects made every row he made on the web
  /// invisible here, which is how a signed-in phone came to draw nothing but
  /// our sample ledger. Both shapes are read now, and a row neither shape
  /// understands is dropped rather than guessed at.
  static List<T> _rows<T>(
    dynamic raw,
    T? Function(Map<String, dynamic>) fromMap,
    T? Function(List<dynamic>) fromRow,
  ) {
    if (raw is! List) return <T>[];
    final List<T> out = <T>[];
    for (final dynamic row in raw) {
      T? made;
      if (row is Map<String, dynamic>) {
        made = fromMap(row);
      } else if (row is List) {
        made = fromRow(row);
      }
      if (made != null) out.add(made);
    }
    return out;
  }

  /// The account's money is in piasters only where the web app wrote it, and
  /// the web app writes its rows as arrays: an amount is stored as
  /// `Math.round(value * 100)` and formatted back by dividing by 100 (the web's
  /// own `W()` formatter, `(i.a/100).toFixed(2)` in its CSV export, and
  /// `Math.round(C*100)` on its entry form). So every array row is read into
  /// pounds by the row parsers in models.dart. The object rows are this app's
  /// own and are already in pounds, which is why they are read as they are.
  static const double kMinorPerUnit = 100;

  static MoneyData fromPayload(Map<String, dynamic> p) {
    final dynamic settingsRaw = p['settings'];
    final dynamic entriesRaw = p['entries'];
    final dynamic accountsRaw = p['accounts'];
    final dynamic categoriesRaw = p['categories'];
    final dynamic budgetsRaw = p['budgets'];
    final dynamic goalsRaw = p['goals'];
    final dynamic billsRaw = p['bills'];
    final Settings settings = settingsRaw is Map<String, dynamic>
        ? Settings.fromJson(settingsRaw)
        : Settings();
    // A payload with no categories is not "he has no categories": it is an
    // account that never carried them. The standard set is the floor, so
    // signing in can never leave him with an empty category sheet.
    // One category per name and type. His document carries nine rows called
    // Uncategorized and four called Transfer, each with its own id, and the
    // picker drew every one of them. Folding them here is the safety net: the
    // document is cleaned too, but a payload from anywhere else cannot put the
    // duplicates back on his screen.
    final _CategoryFold fold = _foldCategories(
      _categoriesOrTree(categoriesRaw),
    );
    final List<Category> cats = fold.categories;
    final List<Entry> parsedEntries = _rows<Entry>(
      entriesRaw,
      Entry.fromJson,
      (List<dynamic> r) => Entry.fromRow(r, cats),
    ).map(fold.apply).toList();
    // If anything fell back to the Uncategorized row and the document has no
    // row by that id, it is added here so the entry is shown under a real
    // category rather than under nothing.
    if (parsedEntries.any(
          (Entry e) => e.categoryId == _CategoryFold.uncategorizedId,
        ) &&
        !cats.any((Category c) => c.id == _CategoryFold.uncategorizedId)) {
      cats.add(
        Category(
          id: _CategoryFold.uncategorizedId,
          en: 'Uncategorized',
          ar: 'غير مصنف',
          group: 'life',
          icon: 'tag',
        ),
      );
    }
    return MoneyData(
      settings: settings,
      entries: parsedEntries,
      accounts: _rows<Account>(accountsRaw, Account.fromJson, Account.fromRow),
      categories: cats,
      budgets: fold.budgets(budgetsRaw),
      goals: _rows<Goal>(goalsRaw, Goal.fromJson, Goal.fromRow),
      bills: _rows<Bill>(billsRaw, Bill.fromJson, Bill.fromRow),
      month: periodKeyOf(DateTime.now(), settings.monthStart),
    );
  }

  /// Categories collapsed by name and type, with the id each duplicate folded
  /// into, so an entry that pointed at a duplicate points at the survivor.
  static _CategoryFold _foldCategories(List<Category> cats) {
    final Map<String, String> survivor = <String, String>{};
    final Map<String, String> remap = <String, String>{};
    final List<Category> out = <Category>[];
    for (final Category c in cats) {
      final bool income = isIncomeId(c.id) || isIncomeId(c.group);
      final String key =
          '${c.en.trim().toLowerCase()}|${c.ar.trim()}|${income ? 'in' : 'out'}|${c.group}';
      final String? have = survivor[key];
      if (have == null) {
        survivor[key] = c.id;
        out.add(c);
        remap[c.id] = c.id;
      } else {
        remap[c.id] = have;
      }
    }
    return _CategoryFold(out, remap);
  }

  static String currentMonth() {
    final DateTime now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}

/// Sample data for the feel test. Every value here is placeholder: the real
/// numbers come from /api/data once sign-in lands.
/// The month [n] months before a `yyyy-MM` key.
String _prev(String month, int n) {
  int y = int.parse(month.split('-').first);
  int m = int.parse(month.split('-').last);
  for (int i = 0; i < n; i++) {
    m -= 1;
    if (m == 0) {
      m = 12;
      y -= 1;
    }
  }
  return '$y-${m.toString().padLeft(2, '0')}';
}

MoneyData demoData() {
  final String m = MoneyStore.currentMonth();
  final String d = '$m-';
  return MoneyData(
    settings: Settings(),
    month: m,
    accounts: <Account>[
      Account(
        id: 'a1',
        name: 'CIB',
        kind: 'bank',
        opening: 21400,
        currency: 'EGP',
      ),
      Account(
        id: 'a2',
        name: 'Cash',
        kind: 'cash',
        opening: 3200,
        currency: 'EGP',
      ),
      Account(
        id: 'a3',
        name: 'Vodafone Cash',
        kind: 'wallet',
        opening: 1650,
        currency: 'EGP',
      ),
      // A card is a debt, so the demo shows one with a limit, something spent on
      // it, and a repayment, rather than only balance accounts.
      Account(
        id: 'a4',
        name: 'CIB Credit Card',
        kind: 'card',
        opening: 0,
        limit: 20000,
        currency: 'EGP',
        icon: 'assets/banks/cib.png',
        keys: <String>['4821'],
      ),
    ],
    categories: MoneyStore.treeCategories(),
    entries: <Entry>[
      Entry(
        id: '108',
        date: '${d}14',
        amount: 24500,
        type: 'in',
        categoryId: 'salary',
        accountId: 'a1',
        merchant: 'Salary',
        month: m,
        time: '09:12',
      ),
      Entry(
        id: '110',
        date: '${d}08',
        amount: 6500,
        type: 'in',
        categoryId: 'freelance',
        accountId: 'a3',
        merchant: 'Site build',
        month: m,
        time: '16:20',
      ),
      Entry(
        id: '109',
        date: '${d}06',
        amount: 1200,
        type: 'in',
        categoryId: 'gift-in',
        accountId: 'a2',
        merchant: 'Birthday',
        month: m,
        time: '13:05',
      ),
      Entry(
        id: '107',
        date: '${d}14',
        amount: 486.5,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
        merchant: 'Carrefour',
        month: m,
        time: '19:40',
      ),
      Entry(
        id: '106',
        date: '${d}13',
        amount: 320,
        type: 'out',
        categoryId: 'restaurants',
        accountId: 'a2',
        merchant: 'Lamoakhza',
        month: m,
        time: '21:05',
      ),
      Entry(
        id: '105',
        date: '${d}13',
        amount: 75,
        type: 'out',
        categoryId: 'taxi',
        accountId: 'a2',
        merchant: 'Uber',
        month: m,
        time: '20:44',
      ),
      Entry(
        id: '104',
        date: '${d}12',
        amount: 1250,
        type: 'out',
        categoryId: 'rent',
        accountId: 'a1',
        merchant: 'Electricity',
        month: m,
        time: '11:02',
      ),
      Entry(
        id: '103',
        date: '${d}11',
        amount: 189,
        type: 'out',
        categoryId: 'pharmacy',
        accountId: 'a1',
        merchant: 'Pharmacy',
        month: m,
        time: '17:20',
      ),
      Entry(
        id: '102',
        date: '${d}10',
        amount: 640,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
        merchant: 'Seoudi',
        month: m,
        time: '18:31',
      ),
      Entry(
        id: '101',
        date: '${d}09',
        amount: 210,
        type: 'out',
        categoryId: 'restaurants',
        accountId: 'a2',
        merchant: 'Breakfast',
        month: m,
        time: '10:15',
      ),
      // The card: two spends, each due 55 days after its own date, and a
      // repayment that is money moved onto the card, never income.
      Entry(
        id: '99',
        date: '${d}04',
        amount: 1250,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a4',
        merchant: 'Amazon',
        month: m,
        time: '12:30',
      ),
      Entry(
        id: '98',
        date: '${d}08',
        amount: 640,
        type: 'out',
        categoryId: 'restaurants',
        accountId: 'a4',
        merchant: 'Buffalo Burger',
        month: m,
        time: '20:10',
      ),
      Entry(
        id: '97',
        date: '${d}13',
        amount: 1500,
        type: 'xfer',
        accountId: 'a1',
        toAccountId: 'a4',
        month: m,
        time: '09:00',
      ),
      // two earlier months, so the Analysis ranges have something to draw
      Entry(
        id: '71',
        date: '${_prev(m, 1)}-03',
        amount: 24500,
        type: 'in',
        categoryId: 'salary',
        accountId: 'a1',
        merchant: 'Salary',
        month: _prev(m, 1),
        time: '09:05',
      ),
      Entry(
        id: '73',
        date: '${_prev(m, 1)}-10',
        amount: 5000,
        type: 'in',
        categoryId: 'freelance',
        accountId: 'a3',
        merchant: 'Logo work',
        month: _prev(m, 1),
        time: '12:40',
      ),
      Entry(
        id: '72',
        date: '${_prev(m, 1)}-20',
        amount: 3000,
        type: 'in',
        categoryId: 'bonus',
        accountId: 'a1',
        merchant: 'Quarter bonus',
        month: _prev(m, 1),
        time: '10:00',
      ),
      Entry(
        id: '70',
        date: '${_prev(m, 1)}-04',
        amount: 9000,
        type: 'out',
        categoryId: 'rent',
        accountId: 'a1',
        merchant: 'Rent',
        month: _prev(m, 1),
        time: '11:00',
      ),
      Entry(
        id: '69',
        date: '${_prev(m, 1)}-09',
        amount: 3800,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
        merchant: 'Groceries',
        month: _prev(m, 1),
        time: '18:20',
      ),
      Entry(
        id: '68',
        date: '${_prev(m, 1)}-16',
        amount: 2600,
        type: 'out',
        categoryId: 'restaurants',
        accountId: 'a2',
        merchant: 'Dinners out',
        month: _prev(m, 1),
        time: '21:30',
      ),
      Entry(
        id: '67',
        date: '${_prev(m, 1)}-21',
        amount: 1100,
        type: 'out',
        categoryId: 'taxi',
        accountId: 'a2',
        merchant: 'Fuel',
        month: _prev(m, 1),
        time: '08:40',
      ),
      Entry(
        id: '66',
        date: '${_prev(m, 1)}-26',
        amount: 1900,
        type: 'out',
        categoryId: 'rent',
        accountId: 'a1',
        merchant: 'Home repairs',
        month: _prev(m, 1),
        time: '13:15',
      ),
      Entry(
        id: '65',
        date: '${_prev(m, 2)}-02',
        amount: 24500,
        type: 'in',
        categoryId: 'salary',
        accountId: 'a1',
        merchant: 'Salary',
        month: _prev(m, 2),
        time: '09:05',
      ),
      Entry(
        id: '74',
        date: '${_prev(m, 2)}-11',
        amount: 4000,
        type: 'in',
        categoryId: 'freelance',
        accountId: 'a3',
        merchant: 'Retainer',
        month: _prev(m, 2),
        time: '15:30',
      ),
      Entry(
        id: '64',
        date: '${_prev(m, 2)}-04',
        amount: 9000,
        type: 'out',
        categoryId: 'rent',
        accountId: 'a1',
        merchant: 'Rent',
        month: _prev(m, 2),
        time: '11:00',
      ),
      Entry(
        id: '63',
        date: '${_prev(m, 2)}-08',
        amount: 4400,
        type: 'out',
        categoryId: 'groceries',
        accountId: 'a1',
        merchant: 'Groceries',
        month: _prev(m, 2),
        time: '18:20',
      ),
      Entry(
        id: '62',
        date: '${_prev(m, 2)}-15',
        amount: 2900,
        type: 'out',
        categoryId: 'restaurants',
        accountId: 'a2',
        merchant: 'Dinners out',
        month: _prev(m, 2),
        time: '21:30',
      ),
      Entry(
        id: '61',
        date: '${_prev(m, 2)}-20',
        amount: 1300,
        type: 'out',
        categoryId: 'taxi',
        accountId: 'a2',
        merchant: 'Fuel',
        month: _prev(m, 2),
        time: '08:40',
      ),
      Entry(
        id: '60',
        date: '${_prev(m, 2)}-24',
        amount: 600,
        type: 'out',
        categoryId: 'pharmacy',
        accountId: 'a1',
        merchant: 'Pharmacy',
        month: _prev(m, 2),
        time: '17:05',
      ),
    ],
    budgets: <String, double>{
      'groceries': 3000,
      'restaurants': 2000,
      'taxi': 900,
    },
    goals: <Goal>[
      Goal(id: 'g1', name: 'New laptop', saved: 12000, target: 28000),
    ],
    bills: <Bill>[
      // Rent falls on the 1st and is unpaid, so the list has a late bill to
      // explain; Adobe is paused, so it has one that is switched off.
      Bill(
        id: 'b1',
        name: 'Internet',
        amount: 450,
        sub: true,
        day: 18,
        accountId: 'a1',
      ),
      Bill(
        id: 'b2',
        name: 'Netflix',
        amount: 165,
        sub: true,
        day: 21,
        paidMonths: <String>[m],
        accountId: 'a2',
      ),
      Bill(id: 'b3', name: 'Gym', amount: 700, day: 27, accountId: 'a1'),
      Bill(id: 'b4', name: 'Rent', amount: 6000, day: 1, accountId: 'a1'),
      Bill(
        id: 'b5',
        name: 'Adobe',
        amount: 220,
        sub: true,
        day: 5,
        paused: true,
        accountId: 'a2',
      ),
    ],
  );
}

/// The app with nothing in it: no accounts, no entries, no seed. Guest mode
/// starts here, so every number on the screen was typed by the person holding
/// the phone.
MoneyData emptyData() {
  return MoneyData(
    settings: Settings(),
    month: MoneyStore.currentMonth(),
    accounts: <Account>[],
    categories: MoneyStore.treeCategories(),
    entries: <Entry>[],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
  );
}

/// The result of folding duplicate categories: the list to show, the map from
/// every old id to the one that survived, and the two helpers that apply it.
class _CategoryFold {
  _CategoryFold(this.categories, this.remap);

  final List<Category> categories;
  final Map<String, String> remap;

  Entry apply(Entry e) {
    if (e.categoryId.isEmpty) return e;
    final String? to = remap[e.categoryId];
    if (to == null) {
      // An id no row carries: the entry still needs a category it can be shown
      // under, so it goes to the one Uncategorized row rather than nowhere.
      return e.withCategory(uncategorizedId);
    }
    if (to == e.categoryId) return e;
    return e.withCategory(to);
  }

  static const String uncategorizedId = 'uncategorized';

  Map<String, double> budgets(dynamic raw) {
    if (raw is! Map) return <String, double>{};
    final Map<String, double> out = <String, double>{};
    raw.forEach((dynamic k, dynamic v) {
      final String id = remap['$k'] ?? '$k';
      out[id] = (out[id] ?? 0) + ((v is num) ? v.toDouble() : 0);
    });
    return out;
  }
}

/// One change made before the account had been read on this launch.
class _HeldWrite {
  _HeldWrite(this.key, this.row);

  final String key;
  final Row row;
}

/// What a delete did, row by row: the rows that are gone and the ones the
/// account would not take, with its own words for each refusal.
class EntryDeleteOutcome {
  const EntryDeleteOutcome({
    this.deleted = const <String>[],
    this.refused = const <String, String>{},
  });

  /// The rows that are gone from the account as well as from the screen.
  final List<String> deleted;

  /// The rows that are still there, id to the reason the account gave.
  final Map<String, String> refused;

  bool get anyRefused => refused.isNotEmpty;
  String get firstRefusal => refused.isEmpty ? '' : refused.values.first;
}
