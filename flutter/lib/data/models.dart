/// Models for the seven money-tracker stores the web app keeps in
/// localStorage and syncs to /api/data. Field names follow the shipped bundle
/// (short keys: `d` date, `a` amount, `t` type, `c` category, `ac` account,
/// `to` destination, `n` note, `m` month, `tm` time, `tags`).
library;

num _num(dynamic v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v.replaceAll(',', '')) ?? 0;
  return 0;
}

String _str(dynamic v, [String fallback = '']) => v is String ? v : fallback;

bool _bool(dynamic v) => v == true || v == 'true' || v == 1;

class Entry {
  Entry({
    required this.id,
    required this.date,
    required this.amount,
    required this.type,
    this.categoryId = '',
    this.accountId = '',
    this.toAccountId = '',
    this.merchant = '',
    this.description = '',
    this.month = '',
    this.time = '',
    this.tags = const <String>[],
    this.billId = '',
  });

  final int id;
  final String date; // yyyy-MM-dd
  final double amount;
  final String type; // out | in | xfer
  final String categoryId;
  final String accountId;
  final String toAccountId;
  final String merchant;
  final String description;
  final String month; // yyyy-MM
  final String time; // HH:mm
  final List<String> tags;

  /// The bill this entry paid, when it was made by the Bills screen. Kept on
  /// the entry so a bill's paid state is the transaction, never a flag of its
  /// own. An empty value means no bill, which is most entries.
  final String billId;

  bool get isIncome => type == 'in';
  bool get isTransfer => type == 'xfer';

  factory Entry.fromJson(Map<String, dynamic> j) {
    final String date = _str(j['d']);
    // The web app's own keys: 'm' is the merchant and 'n' the description. An
    // older build of this app wrote the month into 'm', so a value shaped like
    // YYYY-MM is read as that legacy month and the single note it stored moves
    // to the merchant. That keeps the text he already has on the device.
    final String mRaw = _str(j['m']);
    final bool legacyMonth = RegExp(r'^\d{4}-\d{2}$').hasMatch(mRaw);
    return Entry(
      id: _num(j['id']).toInt(),
      date: date,
      amount: _num(j['a']).toDouble(),
      type: _str(j['t'], 'out'),
      categoryId: _str(j['c']),
      accountId: _str(j['ac']),
      toAccountId: _str(j['to']),
      merchant: legacyMonth ? _str(j['n']) : mRaw,
      description: legacyMonth ? '' : _str(j['n']),
      month: date.length >= 7 ? date.substring(0, 7) : '',
      time: _str(j['tm']),
      tags: (j['tags'] is List) ? (j['tags'] as List).map((e) => '$e').toList() : const <String>[],
      billId: _str(j['bill']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'd': date,
        'a': amount,
        't': type,
        'c': categoryId,
        'ac': accountId,
        if (toAccountId.isNotEmpty) 'to': toAccountId,
        'n': description,
        'm': merchant,
        'tm': time,
        'tags': tags,
        if (billId.isNotEmpty) 'bill': billId,
      };
}

class Account {
  Account({required this.id, required this.name, this.opening = 0, this.kind = 'cash', this.icon = ''});
  final String id;
  final String name;
  final double opening;

  /// cash | bank | wallet | card, the four kinds the live app offers.
  final String kind;
  final String icon;

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: _str(j['id']),
        name: _str(j['name'], _str(j['n'])),
        opening: _num(j['opening'] ?? j['ob'] ?? j['o']).toDouble(),
        kind: _str(j['kind'] ?? j['k'], 'cash'),
        icon: _str(j['icon']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'opening': opening,
        'kind': kind,
        if (icon.isNotEmpty) 'icon': icon,
      };
}

class Category {
  Category({required this.id, required this.en, required this.ar, this.group = '', this.emoji = ''});
  final String id;
  final String en;
  final String ar;
  final String group;
  final String emoji;

  String name(bool useAr) => useAr && ar.isNotEmpty ? ar : en;

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: _str(j['id']),
        en: _str(j['en'], _str(j['name'])),
        ar: _str(j['ar']),
        group: _str(j['g'] ?? j['group']),
        emoji: _str(j['emoji'] ?? j['e']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'en': en,
        'ar': ar,
        if (group.isNotEmpty) 'g': group,
        if (emoji.isNotEmpty) 'emoji': emoji,
      };
}

class Goal {
  Goal({required this.id, required this.name, required this.saved, required this.target});
  final String id;
  final String name;
  final double saved;
  final double target;

  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: _str(j['id']),
        name: _str(j['name'] ?? j['n']),
        saved: _num(j['saved'] ?? j['s']).toDouble(),
        target: _num(j['target'] ?? j['t']).toDouble(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'saved': saved,
        'target': target,
      };
}

class Bill {
  Bill({
    required this.id,
    required this.name,
    required this.amount,
    this.sub = false,
    this.day = 1,
    this.paidMonths = const <String>[],
    this.skippedMonth = '',
    this.paused = false,
    this.accountId = '',
  });
  final String id;
  final String name;
  final double amount;
  final bool sub;

  /// Day of the month the bill falls due, clamped to short months.
  final int day;
  final List<String> paidMonths;

  /// A single month this bill was skipped for, as `yyyy-MM`.
  final String skippedMonth;
  final bool paused;
  final String accountId;

  bool isPaidFor(String month) => paidMonths.contains(month);

  Bill copyWith({List<String>? paidMonths, bool? paused, String? skippedMonth, double? amount}) => Bill(
        id: id,
        name: name,
        amount: amount ?? this.amount,
        sub: sub,
        day: day,
        paidMonths: paidMonths ?? this.paidMonths,
        skippedMonth: skippedMonth ?? this.skippedMonth,
        paused: paused ?? this.paused,
        accountId: accountId,
      );

  /// The due date inside [month], never past the end of a short month.
  String dueIn(String month) {
    final List<String> p = month.split('-');
    final int y = int.tryParse(p.first) ?? 2000;
    final int m = p.length > 1 ? (int.tryParse(p[1]) ?? 1) : 1;
    final int last = DateTime(y, m + 1, 0).day;
    final int d = day.clamp(1, last);
    return '$month-${d.toString().padLeft(2, '0')}';
  }

  /// The next time this bill falls due, on or after [today] (`yyyy-MM-dd`).
  String nextDue(String today) {
    final String month = today.substring(0, 7);
    final String here = dueIn(month);
    if (here.compareTo(today) >= 0) return here;
    final List<String> p = month.split('-');
    int y = int.parse(p.first);
    int m = int.parse(p.last) + 1;
    if (m > 12) {
      m = 1;
      y += 1;
    }
    return dueIn('$y-${m.toString().padLeft(2, '0')}');
  }

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: _str(j['id']),
        name: _str(j['name'] ?? j['n']),
        amount: _num(j['a']).toDouble(),
        sub: _bool(j['sub']),
        day: _num(j['day']).toInt().clamp(1, 31),
        paidMonths: (j['paid'] is List) ? (j['paid'] as List).map((e) => '$e').toList() : const <String>[],
        skippedMonth: _str(j['sk']),
        paused: _bool(j['pz']),
        accountId: _str(j['ac']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'a': amount,
        'sub': sub,
        'day': day,
        'paid': paidMonths,
        if (skippedMonth.isNotEmpty) 'sk': skippedMonth,
        if (paused) 'pz': true,
        if (accountId.isNotEmpty) 'ac': accountId,
      };
}

class Settings {
  Settings({
    this.lang = 'en',
    this.currency = 'EGP',
    this.theme = 'dark',
    this.accent = 'indigo',
    this.name = 'Ahmed Samir',
    this.phone = '+20 100 000 0000',
    this.email = '',
    this.emailVerified = false,
  });
  final String lang;
  final String currency;
  final String theme;
  final String accent;

  /// Who this device belongs to. Kept here rather than fetched, because there
  /// is no account to fetch it from.
  final String name;
  final String phone;
  final String email;

  /// Only ever true after a code for [email] came back confirmed.
  final bool emailVerified;

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        lang: _str(j['lang'], 'en'),
        currency: _str(j['cur'], 'EGP'),
        theme: _str(j['theme'], 'dark'),
        accent: _str(j['accent'], 'indigo'),
        name: _str(j['name'], 'Ahmed Samir'),
        phone: _str(j['phone'], '+20 100 000 0000'),
        email: _str(j['email'], ''),
        emailVerified: j['verified'] == true,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'lang': lang,
        'cur': currency,
        'theme': theme,
        'accent': accent,
      };
}

/// Everything the seven keys hold, plus the month the app is looking at.
class MoneyData {
  MoneyData({
    required this.settings,
    required this.entries,
    required this.accounts,
    required this.categories,
    required this.budgets,
    required this.goals,
    required this.bills,
    this.month = '',
  });

  Settings settings;
  List<Entry> entries;
  List<Account> accounts;
  List<Category> categories;
  Map<String, double> budgets;
  List<Goal> goals;
  List<Bill> bills;
  String month;

  List<Entry> get monthEntries =>
      entries.where((Entry e) => e.month == month && !e.isTransfer).toList();

  double get income => monthEntries.where((Entry e) => e.isIncome).fold<double>(0, (double a, Entry e) => a + e.amount);
  double get spent => monthEntries.where((Entry e) => !e.isIncome).fold<double>(0, (double a, Entry e) => a + e.amount);
  double get balance => income - spent;

  double get totalBalance {
    double total = 0;
    for (final Account a in accounts) {
      total += a.opening;
    }
    for (final Entry e in entries) {
      if (e.type == 'in') total += e.amount;
      if (e.type == 'out') total -= e.amount;
    }
    return total;
  }

  /// The account name behind a bill's account id, or null when none is set.
  String? accountName(String id) {
    if (id.isEmpty) return null;
    for (final Account a in accounts) {
      if (a.id == id) return a.name;
    }
    return null;
  }

  Category? categoryOf(String id) {
    for (final Category c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Spending by category for the ring, capped at [max] rows.
  ///
  /// The tail (and any entry whose category is unknown) folds into a single
  /// [otherLabel] row, so the legend always adds up to the centre figure.
  List<MapEntry<String, double>> ringRows({
    required bool ar,
    required String otherLabel,
    int max = 4,
  }) {
    final Map<String, double> byCat = <String, double>{};
    for (final Entry e in monthEntries) {
      if (e.isIncome) continue;
      byCat[e.categoryId] = (byCat[e.categoryId] ?? 0) + e.amount;
    }
    final List<MapEntry<String, double>> rows = <MapEntry<String, double>>[];
    double other = 0;
    byCat.forEach((String id, double v) {
      final Category? c = categoryOf(id);
      if (c == null) {
        other += v;
        return;
      }
      rows.add(MapEntry<String, double>(c.name(ar), v));
    });
    rows.sort((MapEntry<String, double> a, MapEntry<String, double> b) => b.value.compareTo(a.value));
    if (rows.length > max) {
      for (final MapEntry<String, double> e in rows.sublist(max - 1)) {
        other += e.value;
      }
      rows.removeRange(max - 1, rows.length);
    }
    if (other > 0) rows.add(MapEntry<String, double>(otherLabel, other));
    return rows;
  }

  /// Categories with spending this month, largest first.
  List<MapEntry<Category, double>> get ringSegments {
    final Map<String, double> byCat = <String, double>{};
    for (final Entry e in monthEntries) {
      if (e.isIncome) continue;
      byCat[e.categoryId] = (byCat[e.categoryId] ?? 0) + e.amount;
    }
    final List<MapEntry<Category, double>> rows = <MapEntry<Category, double>>[];
    byCat.forEach((String id, double v) {
      final Category? c = categoryOf(id);
      if (c != null) rows.add(MapEntry<Category, double>(c, v));
    });
    rows.sort((MapEntry<Category, double> a, MapEntry<Category, double> b) => b.value.compareTo(a.value));
    return rows;
  }
}
