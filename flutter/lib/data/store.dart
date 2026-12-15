import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import '../design/tokens.dart';
import '../review.dart';
import 'api.dart';
import 'models.dart';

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

  static const List<String> allKeys = <String>[
    kSettings, kEntries, kAccounts, kCategories, kBudgets, kGoals, kBills,
  ];

  MoneyStore() {
    active = this;
  }

  /// The one store this app runs on, so a shared control can reach it without
  /// threading a parameter through every screen.
  static MoneyStore? active;

  MoneyData data = demoData();
  bool usingDemoData = true;
  bool loaded = false;
  String syncState = 'local';

  /// The pill the shell shows for a moment after a delete, same as the web
  /// app's toast: 2.4s, then gone.
  String toast = '';

  /// What the app is drawing with. Settings changes these, and the root rebuild
  /// redraws every screen, so a theme or language choice takes effect at once.
  bool lightTheme = false;
  String uiLang = 'en';

  /// The accent he picked, by the web app's own name for it.
  String accent = 'indigo';

  /// The session the server handed back, kept in memory only for now.
  String accountToken = '';
  String accountEmail = '';
  bool accountVerified = false;

  bool get signedIn => accountToken.isNotEmpty;

  /// Reads the account's data and makes it this device's data. Read-only: it
  /// never writes to the account, so a load cannot change what is on the
  /// server. Returns null when the account answered, or what went wrong.
  Future<String?> loadFromAccount() async {
    if (accountToken.isEmpty) return 'Not signed in.';
    final DataResult r = await const MoneyApiClient().fetchData(accountToken);
    if (!r.ok) {
      if (r.deadToken) {
        accountToken = '';
        accountEmail = '';
        accountVerified = false;
      }
      notifyListeners();
      if (r.unreachable) return 'Could not reach the account.';
      return r.message ?? 'Could not read the account.';
    }
    final dynamic raw = r.payload!['data'];
    final Map<String, dynamic> decoded = <String, dynamic>{};
    if (raw is Map<String, dynamic>) {
      raw.forEach((String k, dynamic v) {
        if (v is String) {
          try {
            decoded[k] = jsonDecode(v);
          } catch (_) {
            // A key this build cannot parse is left out rather than guessed.
          }
        } else if (v is Map<String, dynamic>) {
          decoded[k] = v;
        }
      });
    }
    data = fromPayload(decoded);
    usingDemoData = false;
    accent = data.settings.accent;
    applyAccent(accentById(accent));
    loaded = true;
    notifyListeners();
    await persist();
    return null;
  }

  /// True when the last write to storage failed, which is the one case the
  /// sheet shows the red not-saved alert.
  bool saveFailed = false;

  /// How many paid marks were dropped because no payment backed them. The Bills
  /// screen says the number once and clears it when he dismisses the line.
  int clearedPaidMarks = 0;

  /// Only the first save after launch reports cleared marks. After that the
  /// mirror is doing its ordinary job, and a mark it drops is one whose payment
  /// he just deleted, which he already watched happen.
  bool _paidMarksReported = false;

  Future<void> setTheme(String theme) async {
    lightTheme = theme == 'light';
    data.settings = Settings(lang: data.settings.lang, currency: data.settings.currency, theme: theme, accent: data.settings.accent);
    notifyListeners();
    await persist();
  }

  Future<void> setAccent(String accentId) async {
    accent = accentId;
    applyAccent(accentById(accentId));
    data.settings = Settings(lang: data.settings.lang, currency: data.settings.currency, theme: data.settings.theme, accent: accentId);
    notifyListeners();
    await persist();
  }

  Future<void> setLang(String lang) async {
    uiLang = lang;
    data.settings = Settings(lang: lang, currency: data.settings.currency, theme: data.settings.theme, accent: data.settings.accent);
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

  Future<void> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> raw = <String, dynamic>{
      'settings': _decode(prefs.getString(kSettings)),
      'entries': _decode(prefs.getString(kEntries)),
      'accounts': _decode(prefs.getString(kAccounts)),
      'categories': _decode(prefs.getString(kCategories)),
      'budgets': _decode(prefs.getString(kBudgets)),
      'goals': _decode(prefs.getString(kGoals)),
      'bills': _decode(prefs.getString(kBills)),
    };
    final bool any = raw.values.any((dynamic v) => v != null);
    if (any) {
      data = fromPayload(raw);
      // Whether what is stored still starts from the demo seed. A saved entry
      // does not turn demo data into his data, so the header keeps saying so
      // until the API brings real numbers.
      usingDemoData = prefs.getString(kDemo) == '1';
    }
    accent = reviewAccent.isNotEmpty ? reviewAccent : data.settings.accent;
    applyAccent(accentById(accent));
    loaded = true;
    notifyListeners();
  }

  /// Adds a category he typed himself. A name that already exists is not
  /// duplicated: the existing one comes back instead, because two categories
  /// with one name would split his history and break the suggestion.
  Future<Category?> addCategory(String name, String emoji) async {
    final String clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return null;
    for (final Category c in data.categories) {
      if (c.en.trim().toLowerCase() == clean.toLowerCase() || (c.ar.trim().isNotEmpty && c.ar.trim() == clean)) {
        return c;
      }
    }
    int next = 1;
    for (final Category c in data.categories) {
      final int n = int.tryParse(c.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (n >= next) next = n + 1;
    }
    final Category created = Category(id: 'u$next', en: clean, ar: clean, emoji: emoji);
    data.categories.add(created);
    await persist();
    return created;
  }

  Future<void> persist() async {
    try {
      await _persist();
      saveFailed = false;
    } catch (_) {
      saveFailed = true;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    _mirrorPaidMarks();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(kSettings, jsonEncode(data.settings.toJson()));
    await prefs.setString(kEntries, jsonEncode(data.entries.map((Entry e) => e.toJson()).toList()));
    await prefs.setString(kAccounts, jsonEncode(data.accounts.map((Account a) => a.toJson()).toList()));
    await prefs.setString(kCategories, jsonEncode(data.categories.map((Category c) => c.toJson()).toList()));
    await prefs.setString(kBudgets, jsonEncode(data.budgets));
    await prefs.setString(kGoals, jsonEncode(data.goals.map((Goal g) => g.toJson()).toList()));
    await prefs.setString(kBills, jsonEncode(data.bills.map((Bill b) => b.toJson()).toList()));
    await prefs.setString(kDemo, usingDemoData ? '1' : '0');
    _paidMarksReported = true;
    syncState = 'saved locally';
  }

  Future<void> saveBudgets(Map<String, double> next) async {
    data.budgets
      ..clear()
      ..addAll(next);
    notifyListeners();
    await persist();
  }

  /// Add or replace a bill. Writes through to storage, so a bill he adds is
  /// still there after leaving the tab.
  Future<void> upsertBill(Bill bill) async {
    final int i = data.bills.indexWhere((Bill b) => b.id == bill.id);
    if (i >= 0) {
      data.bills[i] = bill;
    } else {
      data.bills.add(bill);
    }
    notifyListeners();
    await persist();
  }

  /// Add or replace an entry, and follow it to its month so the screen he
  /// lands on is the month he just wrote into.
  Future<void> deleteEntry(int id) async {
    data.entries.removeWhere((Entry e) => e.id == id);
    notifyListeners();
    await persist();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> upsertEntry(Entry entry) async {
    final int i = data.entries.indexWhere((Entry e) => e.id == entry.id);
    if (i >= 0) {
      data.entries[i] = entry;
    } else {
      data.entries.add(entry);
    }
    if (entry.month.isNotEmpty) data.month = entry.month;
    notifyListeners();
    await persist();
  }

  int nextEntryId() {
    int max = 0;
    for (final Entry e in data.entries) {
      if (e.id > max) max = e.id;
    }
    return max + 1;
  }

  /// Add or replace an account, written through like the bills.
  Future<void> saveAccount(Account account) async {
    final int i = data.accounts.indexWhere((Account a) => a.id == account.id);
    if (i >= 0) {
      data.accounts[i] = account;
    } else {
      data.accounts.add(account);
    }
    notifyListeners();
    await persist();
  }

  Future<void> saveGoal(Goal goal) async {
    final int i = data.goals.indexWhere((Goal g) => g.id == goal.id);
    if (i >= 0) {
      data.goals[i] = goal;
    } else {
      data.goals.add(goal);
    }
    notifyListeners();
    await persist();
  }

  Future<void> deleteGoal(String id) async {
    data.goals.removeWhere((Goal g) => g.id == id);
    notifyListeners();
    await persist();
  }

  String nextGoalId() {
    int max = 0;
    for (final Goal g in data.goals) {
      final int n = int.tryParse(g.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (n > max) max = n;
    }
    return 'g${max + 1}';
  }

  String nextAccountId() {
    int max = 0;
    for (final Account a in data.accounts) {
      final int n = int.tryParse(a.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (n > max) max = n;
    }
    return 'a${max + 1}';
  }

  Future<void> deleteBill(String id) async {
    data.bills.removeWhere((Bill b) => b.id == id);
    notifyListeners();
    await persist();
  }

  /// The entries that paid [bill] in [month]. The bill id on the entry is what
  /// this client writes and reads first; a payment that only matches by
  /// merchant still counts, because the web app may drop an id it does not
  /// know. Matching by merchant alone is safe because two bills may not share
  /// a name.
  List<Entry> billPayments(Bill bill, String month) {
    final String name = bill.name.trim().toLowerCase();
    return data.entries.where((Entry e) {
      if (e.type != 'out' || e.month != month) return false;
      if (e.billId.isNotEmpty) return e.billId == bill.id;
      // The fallback, for a payment that came back from the web app with our
      // id stripped: it has to agree on the name, the money and the account.
      // A manual expense at a shop that happens to share a bill's name is
      // otherwise a false paid mark, which is the one error this screen must
      // not make.
      if (name.isEmpty || e.merchant.trim().toLowerCase() != name) return false;
      if ((e.amount - bill.amount).abs() > 0.005) return false;
      if (bill.accountId.isNotEmpty && e.accountId.isNotEmpty && e.accountId != bill.accountId) return false;
      return true;
    }).toList();
  }

  /// A bill is paid for a month when a transaction paid it. There is no second
  /// answer, which is why the paid list on the bill is written from this and
  /// never read for it.
  bool isBillPaid(Bill bill, String month) => billPayments(bill, month).isNotEmpty;

  /// Payments that name a bill which no longer exists, so the screen can name
  /// them instead of letting them disappear.
  List<Entry> orphanPayments(String month) => data.entries.where((Entry e) {
        if (e.type != 'out' || e.month != month || e.billId.isEmpty) return false;
        return !data.bills.any((Bill b) => b.id == e.billId);
      }).toList();

  /// Records the payment for [bill] as one ordinary entry, written the way the
  /// entry page writes one. The bill's paid state follows from this entry.
  Future<Entry> payBill(Bill bill, {required String accountId, required double amount, required String date}) async {
    final String merchant = bill.name.trim();
    // The category his own payments for this merchant used, else the first
    // expense category, so the payment lands in a real budget row.
    String cat = '';
    for (final Entry e in data.entries) {
      if (e.type == 'out' && e.merchant.trim().toLowerCase() == merchant.toLowerCase() && e.categoryId.isNotEmpty) {
        cat = e.categoryId;
        break;
      }
    }
    if (cat.isEmpty) {
      for (final Category c in data.categories) {
        if (c.group != 'income') {
          cat = c.id;
          break;
        }
      }
    }
    final DateTime n = DateTime.now();
    final Entry entry = Entry(
      id: nextEntryId(),
      date: date,
      amount: amount,
      type: 'out',
      categoryId: cat,
      accountId: accountId,
      merchant: merchant,
      month: date.length >= 7 ? date.substring(0, 7) : '',
      time: '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
      billId: bill.id,
    );
    await upsertEntry(entry);
    return entry;
  }

  /// Un-paying is deleting the transaction, so the screen asks first and names
  /// the entry it is about to remove.
  Future<void> unpayBill(Bill bill, String month) async {
    final Set<int> ids = billPayments(bill, month).map((Entry e) => e.id).toSet();
    data.entries.removeWhere((Entry e) => ids.contains(e.id));
    notifyListeners();
    await persist();
  }

  /// The paid list on each bill is a mirror of the entries, recomputed on every
  /// save so the web app never reads a stale flag, and this client never reads
  /// the flag at all. A month marked paid with no payment behind it is dropped;
  /// the count is kept so the screen can say how many went.
  void _mirrorPaidMarks() {
    int cleared = 0;
    for (int i = 0; i < data.bills.length; i++) {
      final Bill b = data.bills[i];
      final String name = b.name.trim().toLowerCase();
      final Set<String> backed = <String>{};
      for (final Entry e in data.entries) {
        if (e.type != 'out') continue;
        if (e.billId.isNotEmpty) {
          if (e.billId == b.id && e.month.isNotEmpty) backed.add(e.month);
        } else if (name.isNotEmpty && e.merchant.trim().toLowerCase() == name && e.month.isNotEmpty) {
          backed.add(e.month);
        }
      }
      final List<String> next = backed.toList()..sort();
      final bool same = next.length == b.paidMonths.length && next.every(b.paidMonths.contains);
      if (same) continue;
      for (final String m in b.paidMonths) {
        if (!backed.contains(m)) cleared++;
      }
      data.bills[i] = b.copyWith(paidMonths: next);
    }
    if (cleared > 0 && !_paidMarksReported) clearedPaidMarks += cleared;
  }

  Future<void> setBillState(String id, {required bool paused, required String skippedMonth}) async {
    final int i = data.bills.indexWhere((Bill b) => b.id == id);
    if (i < 0) return;
    final Bill cur = data.bills[i];
    data.bills[i] = Bill(
      id: cur.id,
      name: cur.name,
      amount: cur.amount,
      sub: cur.sub,
      day: cur.day,
      paidMonths: cur.paidMonths,
      skippedMonth: skippedMonth,
      paused: paused,
      accountId: cur.accountId,
    );
    notifyListeners();
    await persist();
  }

  String nextBillId() {
    int max = 0;
    for (final Bill b in data.bills) {
      final int n = int.tryParse(b.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (n > max) max = n;
    }
    return 'b${max + 1}';
  }

  dynamic _decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  static MoneyData fromPayload(Map<String, dynamic> p) {
    final dynamic settingsRaw = p['settings'];
    final dynamic entriesRaw = p['entries'];
    final dynamic accountsRaw = p['accounts'];
    final dynamic categoriesRaw = p['categories'];
    final dynamic budgetsRaw = p['budgets'];
    final dynamic goalsRaw = p['goals'];
    final dynamic billsRaw = p['bills'];
    return MoneyData(
      settings: settingsRaw is Map<String, dynamic> ? Settings.fromJson(settingsRaw) : Settings(),
      entries: entriesRaw is List
          ? entriesRaw.whereType<Map<String, dynamic>>().map(Entry.fromJson).toList()
          : <Entry>[],
      accounts: accountsRaw is List
          ? accountsRaw.whereType<Map<String, dynamic>>().map(Account.fromJson).toList()
          : <Account>[],
      categories: categoriesRaw is List
          ? categoriesRaw.whereType<Map<String, dynamic>>().map(Category.fromJson).toList()
          : <Category>[],
      budgets: budgetsRaw is Map
          ? budgetsRaw.map((dynamic k, dynamic v) => MapEntry<String, double>('$k', (v is num) ? v.toDouble() : 0))
          : <String, double>{},
      goals: goalsRaw is List
          ? goalsRaw.whereType<Map<String, dynamic>>().map(Goal.fromJson).toList()
          : <Goal>[],
      bills: billsRaw is List
          ? billsRaw.whereType<Map<String, dynamic>>().map(Bill.fromJson).toList()
          : <Bill>[],
      month: currentMonth(),
    );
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
      Account(id: 'a1', name: 'CIB', kind: 'bank', opening: 21400),
      Account(id: 'a2', name: 'Cash', kind: 'cash', opening: 3200),
      Account(id: 'a3', name: 'Vodafone Cash', kind: 'wallet', opening: 1650),
    ],
    categories: <Category>[
      Category(id: 'c1', en: 'Groceries', ar: 'بقالة', emoji: 'S'),
      Category(id: 'c2', en: 'Dining', ar: 'أكل برة', emoji: 'D'),
      Category(id: 'c3', en: 'Transport', ar: 'مواصلات', emoji: 'T'),
      Category(id: 'c4', en: 'Home', ar: 'البيت', emoji: 'H'),
      Category(id: 'c5', en: 'Health', ar: 'صحة', emoji: 'X'),
      Category(id: 'c6', en: 'Salary', group: 'income', ar: 'المرتب', emoji: 'S'),
      Category(id: 'c7', en: 'Freelance', group: 'income', ar: 'شغل حر', emoji: 'F'),
      Category(id: 'c8', en: 'Gift received', group: 'income', ar: 'هدية جاتلي', emoji: 'G'),
      Category(id: 'c9', en: 'Bonus', group: 'income', ar: 'بونص', emoji: 'B'),
    ],
    entries: <Entry>[
      Entry(id: 108, date: '${d}14', amount: 24500, type: 'in', categoryId: 'c6', accountId: 'a1', merchant: 'Salary', month: m, time: '09:12'),
      Entry(id: 110, date: '${d}08', amount: 6500, type: 'in', categoryId: 'c7', accountId: 'a3', merchant: 'Site build', month: m, time: '16:20'),
      Entry(id: 109, date: '${d}06', amount: 1200, type: 'in', categoryId: 'c8', accountId: 'a2', merchant: 'Birthday', month: m, time: '13:05'),
      Entry(id: 107, date: '${d}14', amount: 486.5, type: 'out', categoryId: 'c1', accountId: 'a1', merchant: 'Carrefour', month: m, time: '19:40'),
      Entry(id: 106, date: '${d}13', amount: 320, type: 'out', categoryId: 'c2', accountId: 'a2', merchant: 'Lamoakhza', month: m, time: '21:05'),
      Entry(id: 105, date: '${d}13', amount: 75, type: 'out', categoryId: 'c3', accountId: 'a2', merchant: 'Uber', month: m, time: '20:44'),
      Entry(id: 104, date: '${d}12', amount: 1250, type: 'out', categoryId: 'c4', accountId: 'a1', merchant: 'Electricity', month: m, time: '11:02'),
      Entry(id: 103, date: '${d}11', amount: 189, type: 'out', categoryId: 'c5', accountId: 'a1', merchant: 'Pharmacy', month: m, time: '17:20'),
      Entry(id: 102, date: '${d}10', amount: 640, type: 'out', categoryId: 'c1', accountId: 'a1', merchant: 'Seoudi', month: m, time: '18:31'),
      Entry(id: 101, date: '${d}09', amount: 210, type: 'out', categoryId: 'c2', accountId: 'a2', merchant: 'Breakfast', month: m, time: '10:15'),
      // two earlier months, so the Analysis ranges have something to draw
      Entry(id: 71, date: '${_prev(m, 1)}-03', amount: 24500, type: 'in', categoryId: 'c6', accountId: 'a1', merchant: 'Salary', month: _prev(m, 1), time: '09:05'),
      Entry(id: 73, date: '${_prev(m, 1)}-10', amount: 5000, type: 'in', categoryId: 'c7', accountId: 'a3', merchant: 'Logo work', month: _prev(m, 1), time: '12:40'),
      Entry(id: 72, date: '${_prev(m, 1)}-20', amount: 3000, type: 'in', categoryId: 'c9', accountId: 'a1', merchant: 'Quarter bonus', month: _prev(m, 1), time: '10:00'),
      Entry(id: 70, date: '${_prev(m, 1)}-04', amount: 9000, type: 'out', categoryId: 'c4', accountId: 'a1', merchant: 'Rent', month: _prev(m, 1), time: '11:00'),
      Entry(id: 69, date: '${_prev(m, 1)}-09', amount: 3800, type: 'out', categoryId: 'c1', accountId: 'a1', merchant: 'Groceries', month: _prev(m, 1), time: '18:20'),
      Entry(id: 68, date: '${_prev(m, 1)}-16', amount: 2600, type: 'out', categoryId: 'c2', accountId: 'a2', merchant: 'Dinners out', month: _prev(m, 1), time: '21:30'),
      Entry(id: 67, date: '${_prev(m, 1)}-21', amount: 1100, type: 'out', categoryId: 'c3', accountId: 'a2', merchant: 'Fuel', month: _prev(m, 1), time: '08:40'),
      Entry(id: 66, date: '${_prev(m, 1)}-26', amount: 1900, type: 'out', categoryId: 'c4', accountId: 'a1', merchant: 'Home repairs', month: _prev(m, 1), time: '13:15'),
      Entry(id: 65, date: '${_prev(m, 2)}-02', amount: 24500, type: 'in', categoryId: 'c6', accountId: 'a1', merchant: 'Salary', month: _prev(m, 2), time: '09:05'),
      Entry(id: 74, date: '${_prev(m, 2)}-11', amount: 4000, type: 'in', categoryId: 'c7', accountId: 'a3', merchant: 'Retainer', month: _prev(m, 2), time: '15:30'),
      Entry(id: 64, date: '${_prev(m, 2)}-04', amount: 9000, type: 'out', categoryId: 'c4', accountId: 'a1', merchant: 'Rent', month: _prev(m, 2), time: '11:00'),
      Entry(id: 63, date: '${_prev(m, 2)}-08', amount: 4400, type: 'out', categoryId: 'c1', accountId: 'a1', merchant: 'Groceries', month: _prev(m, 2), time: '18:20'),
      Entry(id: 62, date: '${_prev(m, 2)}-15', amount: 2900, type: 'out', categoryId: 'c2', accountId: 'a2', merchant: 'Dinners out', month: _prev(m, 2), time: '21:30'),
      Entry(id: 61, date: '${_prev(m, 2)}-20', amount: 1300, type: 'out', categoryId: 'c3', accountId: 'a2', merchant: 'Fuel', month: _prev(m, 2), time: '08:40'),
      Entry(id: 60, date: '${_prev(m, 2)}-24', amount: 600, type: 'out', categoryId: 'c5', accountId: 'a1', merchant: 'Pharmacy', month: _prev(m, 2), time: '17:05'),
    ],
    budgets: <String, double>{'c1': 3000, 'c2': 2000, 'c3': 900},
    goals: <Goal>[Goal(id: 'g1', name: 'New laptop', saved: 12000, target: 28000)],
    bills: <Bill>[
      // Rent falls on the 1st and is unpaid, so the list has a late bill to
      // explain; Adobe is paused, so it has one that is switched off.
      Bill(id: 'b1', name: 'Internet', amount: 450, sub: true, day: 18, accountId: 'a1'),
      Bill(id: 'b2', name: 'Netflix', amount: 165, sub: true, day: 21, paidMonths: <String>[m], accountId: 'a2'),
      Bill(id: 'b3', name: 'Gym', amount: 700, day: 27, accountId: 'a1'),
      Bill(id: 'b4', name: 'Rent', amount: 6000, day: 1, accountId: 'a1'),
      Bill(id: 'b5', name: 'Adobe', amount: 220, sub: true, day: 5, paused: true, accountId: 'a2'),
    ],
  );
}
