/// Models for the seven money-tracker stores the web app keeps in
/// localStorage and syncs to /api/data. Field names follow the shipped bundle
/// (short keys: `d` date, `a` amount, `t` type, `c` category, `ac` account,
/// `to` destination, `n` note, `m` month, `tm` time, `tags`).
library;

import 'format.dart';
import 'installment.dart';
import 'ids.dart';
import 'period.dart';

num _num(dynamic v) {
  if (v is num) return v;
  if (v is String)
    return num.tryParse(toLatinDigits(v).replaceAll(',', '')) ?? 0;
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
    this.source = '',
    this.pic = '',
  });

  /// A copy with one field changed. Used when a category is deleted: the entry
  /// itself does not change, only where it is filed.
  Entry copyWith({
    String? categoryId,
    String? accountId,
    String? merchant,
    String? pic,
    String? source,
    String? billId,
  }) => Entry(
    id: id,
    date: date,
    amount: amount,
    type: type,
    categoryId: categoryId ?? this.categoryId,
    accountId: accountId ?? this.accountId,
    toAccountId: toAccountId,
    merchant: merchant ?? this.merchant,
    description: description,
    month: month,
    time: time,
    tags: tags,
    billId: billId ?? this.billId,
    source: source ?? this.source,
    pic: pic ?? this.pic,
  );

  /// The row's id. A uuid for a row this app made; a number as text for a row
  /// the web app made before ids were uuids. Both are strings so nothing has to
  /// know which kind it is holding.
  final String id;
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

  /// What wrote this row when it was not his own typing: 'sms' for a row the
  /// automation made out of a bank message, empty for everything else. It is
  /// the only way to tell an automation row from his, so it is written from
  /// now on and never invented for rows that predate it.
  final String source;

  /// The key of one picture he attached to this entry, if any - a key and
  /// nothing else. The bytes live in the attachment store, so a document never
  /// grows by an image and the web version, which does not know the key, draws
  /// the row exactly as it did.
  final String pic;

  bool get isIncome => type == 'in';
  bool get isTransfer => type == 'xfer';

  /// A copy with the category replaced, used once when old categories are
  /// remapped onto the tree. Nothing else about the entry changes.
  Entry withCategory(String id) => Entry(
    id: this.id,
    date: date,
    amount: amount,
    type: type,
    categoryId: id,
    accountId: accountId,
    toAccountId: toAccountId,
    merchant: merchant,
    description: description,
    month: month,
    time: time,
    tags: tags,
    billId: billId,
    source: source,
    pic: pic,
  );

  factory Entry.fromJson(Map<String, dynamic> j) {
    final String date = _str(j['d']);
    // The web app's own keys: 'm' is the merchant and 'n' the description. An
    // older build of this app wrote the month into 'm', so a value shaped like
    // YYYY-MM is read as that legacy month and the single note it stored moves
    // to the merchant. That keeps the text he already has on the device.
    final String mRaw = _str(j['m']);
    final bool legacyMonth = RegExp(r'^\d{4}-\d{2}$').hasMatch(mRaw);
    return Entry(
      id: '${j['id'] ?? ''}'.trim(),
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
      tags: (j['tags'] is List)
          ? (j['tags'] as List).map((e) => '$e').toList()
          : const <String>[],
      billId: _str(j['bill']),
      source: _str(j['src']),
      pic: _str(j['p']),
    );
  }

  /// The web app's own row for an entry, as the account document stores it:
  /// `[id, yyyymmdd, type, amount, category, account, note, to, merchant, time,
  /// tags]`. The type is 1 for money in, 2 for a transfer and 0 for money out,
  /// and the category is either an id or a position in the categories list.
  ///
  /// A row that is not that shape returns null rather than a half-read entry:
  /// a wrong row in his ledger is worse than a missing one.
  static Entry? fromRow(List<dynamic> r, List<Category> cats) {
    if (r.length < 6) return null;
    final String compact = '${r[1]}';
    if (compact.length != 8 || int.tryParse(compact) == null) return null;
    // The web stores money in piasters; this app works in pounds.
    final double amount = _num(r[3]).toDouble() / 100;
    if (amount == 0) return null;
    final dynamic rawCat = r[4];
    String cat = '';
    if (rawCat is String) {
      cat = rawCat;
    } else {
      // A number here is an id first and a position only when it is not one.
      // His document numbers its categories: row 2 of 29 November carries 44,
      // the id of Uncategorized, and reading 44 as a position landed it on the
      // 45th category of the app's own tree - Laundry - so five transfers were
      // titled and filed as laundry. A position is still honoured for an older
      // document that stored one, but only when no category has that id.
      final int n = _num(rawCat).toInt();
      final String asId = '$n';
      if (cats.any((Category c) => c.id == asId)) {
        cat = asId;
      } else if (n >= 0 && n < cats.length) {
        cat = cats[n].id;
      }
    }
    final String date =
        '${compact.substring(0, 4)}-${compact.substring(4, 6)}-${compact.substring(6)}';
    final int type = _num(r[2]).toInt();
    // The account is whatever the row names, read as text. It used to be parsed
    // as a number, which was right while accounts were numbered 1 to 8 and
    // silently wrong the moment they became a1 to a7: every row came back with
    // no account at all, so Accounts could not find a single entry and showed
    // opening balances, while Home (which adds every entry without joining)
    // still looked right.
    final String acct = '${r[5] ?? ''}'.trim();
    final String to = r.length > 7 ? '${r[7] ?? ''}'.trim() : '';
    final String tagsRaw = r.length > 10 ? '${r[10]}' : '';
    return Entry(
      id: '${r[0] ?? ''}'.trim(),
      date: date,
      amount: amount,
      type: type == 1 ? 'in' : (type == 2 ? 'xfer' : 'out'),
      categoryId: cat,
      accountId: acct,
      toAccountId: to,
      merchant: r.length > 8 ? '${r[8]}' : '',
      description: r.length > 6 ? '${r[6]}' : '',
      month: date.substring(0, 7),
      time: r.length > 9 ? '${r[9]}' : '',
      tags: tagsRaw.isEmpty
          ? const <String>[]
          : tagsRaw.split('|').where((String t) => t.isNotEmpty).toList(),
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
    if (source.isNotEmpty) 'src': source,
    if (pic.isNotEmpty) 'p': pic,
  };
}

class Account {
  Account({
    required this.id,
    required this.name,
    this.opening = 0,
    this.kind = 'cash',
    this.icon = '',
    this.currency = '',
    this.limit = 0,
    this.graceDays = 0,
    this.keys = const <String>[],
    this.pic = '',
    this.addInstapayFee = false,
  });
  final String id;
  final String name;
  final double opening;

  /// The credit limit on a card account. Zero on every other kind, and on a
  /// card made before limits existed.
  final double limit;

  /// How many days this card gives him to pay, the day of the purchase counting
  /// as day 1. Zero means the usual 55, which is what a card made before the
  /// setting existed gets.
  final int graceDays;

  /// What a message can call this account: last four digits, a longer digit
  /// run, a bank name, a label he uses. The automation tries every key of every
  /// account and lands the message on the one it names. A list rather than one
  /// field, because one bank can print a card number in one message and a
  /// wallet name in the next.
  final List<String> keys;

  /// The key of a logo he chose from his own device, if any - a key and nothing
  /// else. The picture lives in the attachment store, never in the document, and
  /// a bank he added is drawn from it exactly like a built-in one.
  final String pic;

  /// This account's own currency. Empty on an account made before currencies
  /// existed, which means the default currency in Settings.
  final String currency;

  /// Whether this account's bank leaves InstaPay's fee out of its messages.
  /// Off by default: some banks (HSBC) already print the fee inside the amount,
  /// and a fee added there would be charged twice. It belongs to the account,
  /// not to the automation, so it is set on the account itself.
  final bool addInstapayFee;

  /// cash | bank | wallet | card, the four kinds the live app offers.
  final String kind;
  final String icon;

  /// The web app's row for an account: `[id, name, kind, opening]`, with a
  /// numeric id. It carries no limit, icon or currency, so those stay at their
  /// defaults rather than being invented.
  static Account? fromRow(List<dynamic> r) {
    if (r.length < 2) return null;
    final int id = _num(r[0]).toInt();
    final String name = '${r[1]}'.trim();
    if (id <= 0 || name.isEmpty) return null;
    final String kind = r.length > 2 ? '${r[2]}' : 'cash';
    return Account(
      id: '$id',
      name: name,
      kind: kind.isEmpty ? 'cash' : kind,
      opening: _num(r.length > 3 ? r[3] : null).toDouble() / 100,
    );
  }

  factory Account.fromJson(Map<String, dynamic> j) => Account(
    currency: _str(j['cur']),
    id: _str(j['id']),
    name: _str(j['name'], _str(j['n'])),
    opening: _num(j['opening'] ?? j['ob'] ?? j['o']).toDouble(),
    kind: _str(j['kind'] ?? j['k'], 'cash'),
    icon: _str(j['icon']),
    pic: _str(j['pic']),
    limit: _num(j['limit']).toDouble(),
    graceDays: _num(j['days']).round(),
    addInstapayFee: j['ipfee'] == true,
    keys: j['keys'] is List
        ? (j['keys'] as List)
              .map((dynamic k) => '$k'.trim())
              .where((String k) => k.isNotEmpty)
              .toList()
        : <String>[if (_str(j['last4']).isNotEmpty) _str(j['last4'])],
  );

  /// The same account with one more way a message can name it.
  Account withKey(String key) => Account(
    id: id,
    name: name,
    opening: opening,
    kind: kind,
    icon: icon,
    currency: currency,
    limit: limit,
    graceDays: graceDays,
    keys: <String>[...keys, key],
    pic: pic,
    addInstapayFee: addInstapayFee,
  );

  Account withoutKey(String key) => Account(
    id: id,
    name: name,
    opening: opening,
    kind: kind,
    icon: icon,
    currency: currency,
    limit: limit,
    graceDays: graceDays,
    keys: keys.where((String k) => k != key).toList(),
    pic: pic,
    addInstapayFee: addInstapayFee,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'opening': opening,
    'kind': kind,
    if (limit != 0) 'limit': limit,
    if (graceDays != 0) 'days': graceDays,
    if (keys.isNotEmpty) 'keys': keys,
    if (currency.isNotEmpty) 'cur': currency,
    if (icon.isNotEmpty) 'icon': icon,
    if (pic.isNotEmpty) 'pic': pic,
    if (addInstapayFee) 'ipfee': true,
  };
}

/// One charge on a credit card that has not been paid back yet.
class CardCharge {
  const CardCharge({required this.amount, required this.due});
  final double amount;
  final DateTime due;
}

/// Which account a message names, and whether it names two equally.
class AccountMatch {
  const AccountMatch(this.account, {this.ambiguous = false, this.weak = false});
  final Account? account;

  /// True when two accounts matched just as well. The message is held rather
  /// than guessed onto one of them.
  final bool ambiguous;

  /// The only thing that named the account is a word two banks share, so the
  /// row is written and marked for review rather than filed as certain.
  final bool weak;
}

/// Whether this main category heads the income tree.
///
/// The name is the last thing that still says so: a row that came from an
/// import before the ids were uuids carries an id of its own, and the tree on
/// the phone is the one the entries' `in` kind has to line up with.
bool isIncomeTree(Category c) =>
    isIncomeId(c.id) ||
    c.en.trim().toLowerCase() == 'income' ||
    c.ar.trim() == 'الدخل';

class Category {
  Category({
    required this.id,
    required this.en,
    required this.ar,
    this.group = '',
    this.icon = '',
    this.emoji = '',
    this.pic = '',
  });
  final String id;
  final String en;
  final String ar;

  /// The main category this one sits under, or empty on a main category.
  final String group;

  /// The web app's icon name (`cart`, `flame`, ...), so a category carries the
  /// same mark here as it does there. Empty on anything made before the tree.
  final String icon;

  /// A single character the first build used in place of an icon. Kept so a
  /// category he made then still draws something recognisable.
  final String emoji;

  /// The key of a picture he chose, if any - a key and nothing else. The bytes
  /// live in the app's own attachment store, never in the document, so his
  /// ledger keeps the size it has. The web app ignores a key it does not know
  /// and draws `icon`, so a document written here still reads there.
  final String pic;

  bool get isMain => group.isEmpty;

  String name(bool useAr) => useAr && ar.isNotEmpty ? ar : en;

  Category copyWith({String? en, String? ar, String? group, String? icon}) =>
      Category(
        id: id,
        en: en ?? this.en,
        ar: ar ?? this.ar,
        group: group ?? this.group,
        icon: icon ?? this.icon,
        emoji: emoji,
        pic: pic,
      );

  /// A category in the web app's array shape: `[id, en, ar, group, icon]`.
  /// Anything shorter than two fields is not a category and is not guessed at.
  static Category? fromRow(List<dynamic> r) {
    if (r.length < 2) return null;
    final String id = '${r[0]}';
    if (id.isEmpty) return null;
    return Category(
      id: id,
      en: '${r[1]}',
      ar: r.length > 2 ? '${r[2]}' : '${r[1]}',
      group: r.length > 3 ? '${r[3]}' : '',
      icon: r.length > 4 ? '${r[4]}' : '',
    );
  }

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: _str(j['id']),
    en: _str(j['en'], _str(j['name'])),
    ar: _str(j['ar']),
    group: _str(j['g'] ?? j['group']),
    icon: _str(j['ic'] ?? j['icon']),
    emoji: _str(j['emoji'] ?? j['e']),
    pic: _str(j['pic']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'en': en,
    'ar': ar,
    if (group.isNotEmpty) 'g': group,
    if (icon.isNotEmpty) 'ic': icon,
    if (emoji.isNotEmpty) 'emoji': emoji,
    if (pic.isNotEmpty) 'pic': pic,
  };
}

class Goal {
  Goal({
    required this.id,
    required this.name,
    required this.saved,
    required this.target,
  });
  final String id;
  final String name;
  final double saved;
  final double target;

  double get progress =>
      target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();

  /// The web app's row for a goal: `[id, name, target, saved]`.
  static Goal? fromRow(List<dynamic> r) {
    if (r.length < 2) return null;
    final int id = _num(r[0]).toInt();
    final String name = '${r[1]}'.trim();
    if (id <= 0 || name.isEmpty) return null;
    return Goal(
      id: '$id',
      name: name,
      target: _num(r.length > 2 ? r[2] : null).toDouble() / 100,
      saved: _num(r.length > 3 ? r[3] : null).toDouble() / 100,
    );
  }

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

/// The due day a bill form was given, or null when it is not a day of a month.
/// An empty field means the first, which is what the form's hint says; a value
/// outside 1..31 is refused rather than quietly clamped to 31.
int? parseDueDay(String text) {
  final String t = text.trim();
  if (t.isEmpty) return 1;
  final int? n = int.tryParse(toLatinDigits(t));
  if (n == null || n < 1 || n > 31) return null;
  return n;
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
    this.categoryId = '',
    this.startMonth = '',
    this.endMonth = '',
  });
  final String id;
  final String name;
  final double amount;
  final bool sub;

  /// The period this bill starts in, `yyyy-MM`. Empty means "no start": every
  /// bill made before this existed keeps firing as it always did.
  final String startMonth;

  /// The last period this bill falls due in, `yyyy-MM`. Empty means no end.
  /// When it is past, the bill stops reminding and stops appearing in Coming
  /// up; it is not deleted and its history stays.
  final String endMonth;

  /// Day of the month the bill falls due, clamped to short months.
  final int day;
  final List<String> paidMonths;

  /// A single month this bill was skipped for, as `yyyy-MM`.
  final String skippedMonth;
  final bool paused;
  final String accountId;

  /// What this bill is for, so the payment it makes lands in that category and
  /// not in whatever the entry form happens to start with. Empty on a bill
  /// made before bills carried one.
  final String categoryId;

  bool isPaidFor(String month) => paidMonths.contains(month);

  /// Whether this bill falls due at all in [month] (`yyyy-MM`). Both ends are
  /// honoured: a bill that starts next month is not due this one, and a plan
  /// that ran twelve months is finished after the twelfth.
  bool activeIn(String month) {
    if (month.isEmpty) return true;
    if (startMonth.isNotEmpty && month.compareTo(startMonth) < 0) return false;
    if (endMonth.isNotEmpty && month.compareTo(endMonth) > 0) return false;
    return true;
  }

  /// True once the window has closed: no more reminders, no more Coming up.
  bool endedBy(String today) {
    if (endMonth.isEmpty || today.length < 7) return false;
    return today.substring(0, 7).compareTo(endMonth) > 0;
  }

  /// The web app's row for a bill: `[id, name, amount, day, account, sub,
  /// paid months, paused, keys]`, with the paid months joined by `|`.
  static Bill? fromRow(List<dynamic> r) {
    if (r.length < 2) return null;
    final int id = _num(r[0]).toInt();
    final String name = '${r[1]}'.trim();
    if (id <= 0 || name.isEmpty) return null;
    final int day = _num(r.length > 3 ? r[3] : null).toInt().clamp(1, 31);
    final String paidRaw = r.length > 6 ? '${r[6]}' : '';
    final int acct = r.length > 4 ? _num(r[4]).toInt() : 0;
    return Bill(
      id: '$id',
      name: name,
      amount: _num(r.length > 2 ? r[2] : null).toDouble() / 100,
      day: day,
      accountId: acct > 0 ? '$acct' : '',
      sub: r.length > 5 && _num(r[5]).toInt() == 1,
      paidMonths: paidRaw.isEmpty
          ? const <String>[]
          : paidRaw.split('|').where((String m) => m.isNotEmpty).toList(),
      paused: r.length > 7 && _num(r[7]).toInt() == 1,
      categoryId: r.length > 8 ? '${r[8]}' : '',
    );
  }

  Bill copyWith({
    List<String>? paidMonths,
    bool? paused,
    String? skippedMonth,
    double? amount,
    String? categoryId,
    String? startMonth,
    String? endMonth,
  }) => Bill(
    id: id,
    name: name,
    amount: amount ?? this.amount,
    sub: sub,
    day: day,
    paidMonths: paidMonths ?? this.paidMonths,
    skippedMonth: skippedMonth ?? this.skippedMonth,
    paused: paused ?? this.paused,
    accountId: accountId,
    categoryId: categoryId ?? this.categoryId,
    startMonth: startMonth ?? this.startMonth,
    endMonth: endMonth ?? this.endMonth,
  );

  /// The due date inside the period named [month], never past the end of a
  /// short month.
  ///
  /// The day is counted inside the PERIOD, not inside the calendar month that
  /// names it: with a month that starts on the 25th, the period named 2026-11
  /// runs from 25 Nov to 24 Dec, so a bill due on the 1st falls on 1 Dec - and
  /// not on 1 Nov, a date the period does not even contain. That was a bill in
  /// the period after the one it was due in reading Overdue.
  String dueIn(String month, {int startDay = 1}) {
    final DateTime start = periodStartOf(month, startDay);
    int y = start.year;
    int m = start.month;
    int d = day.clamp(1, DateTime(y, m + 1, 0).day);
    DateTime at = DateTime(y, m, d);
    if (at.isBefore(start)) {
      final DateTime next = DateTime(y, m + 1, 1);
      y = next.year;
      m = next.month;
      d = day.clamp(1, DateTime(y, m + 1, 0).day);
      at = DateTime(y, m, d);
    }
    return '${at.year.toString().padLeft(4, '0')}-'
        '${at.month.toString().padLeft(2, '0')}-'
        '${at.day.toString().padLeft(2, '0')}';
  }

  /// The next time this bill falls due, on or after [today] (`yyyy-MM-dd`).
  /// Empty when its window has closed or has not opened yet.
  String nextDue(String today, {int startDay = 1}) {
    String month = periodKeyOfDate(today, startDay);
    if (month.isEmpty) month = periodKeyOf(DateTime.now(), startDay);
    if (startMonth.isNotEmpty && month.compareTo(startMonth) < 0) {
      month = startMonth;
    }
    for (int guard = 0; guard < 240; guard++) {
      if (!activeIn(month)) return '';
      final String here = dueIn(month, startDay: startDay);
      if (here.compareTo(today) >= 0) return here;
      month = shiftPeriodKey(month, 1);
    }
    return '';
  }

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
    id: _str(j['id']),
    name: _str(j['name'] ?? j['n']),
    amount: _num(j['a']).toDouble(),
    sub: _bool(j['sub']),
    day: _num(j['day']).toInt().clamp(1, 31),
    paidMonths: (j['paid'] is List)
        ? (j['paid'] as List).map((e) => '$e').toList()
        : const <String>[],
    skippedMonth: _str(j['sk']),
    paused: _bool(j['pz']),
    accountId: _str(j['ac']),
    categoryId: _str(j['cat']),
    startMonth: _str(j['st']),
    endMonth: _str(j['en']),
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
    if (categoryId.isNotEmpty) 'cat': categoryId,
    if (startMonth.isNotEmpty) 'st': startMonth,
    if (endMonth.isNotEmpty) 'en': endMonth,
  };
}

class Settings {
  Settings({
    this.lang = 'en',
    this.country = 'EG',
    this.currency = 'EGP',
    this.theme = 'dark',
    this.accent = 'indigo',
    // A new account starts with nothing invented: no name. Anything
    // already stored on an existing account is read from its own document and
    // is untouched by these defaults.
    this.name = '',
    this.nameEn = '',
    this.email = '',
    this.emailVerified = false,
    this.monthStart = 1,
    this.avatar = '',
  });
  final String lang;

  /// Where he is, as an ISO country code. It only picks the default currency;
  /// the two are separate settings, so he can keep EGP while living elsewhere.
  final String country;

  /// The currency new accounts and new entries start in. It is a default, never
  /// a relabel: changing it does not touch a single amount already recorded.
  final String currency;
  final String theme;
  final String accent;

  /// The same settings with one field changed, so a setter cannot quietly drop
  /// a field it did not know about.
  Settings copyWith({
    String? lang,
    String? country,
    String? currency,
    String? theme,
    String? accent,
    String? name,
    String? nameEn,
    String? email,
    bool? emailVerified,
    int? monthStart,
    String? avatar,
  }) => Settings(
    lang: lang ?? this.lang,
    country: country ?? this.country,
    currency: currency ?? this.currency,
    theme: theme ?? this.theme,
    accent: accent ?? this.accent,
    name: name ?? this.name,
    nameEn: nameEn ?? this.nameEn,
    email: email ?? this.email,
    emailVerified: emailVerified ?? this.emailVerified,
    monthStart: monthStart ?? this.monthStart,
    avatar: avatar ?? this.avatar,
  );

  /// Who this device belongs to. Kept here rather than fetched, because there
  /// is no account to fetch it from.
  final String name;

  /// The same name in English. Kept apart rather than transliterated, so the
  /// report can print his name the way the language of the page reads it, and
  /// so an Arabic name is never drawn inside an English line.
  final String nameEn;
  final String email;

  /// Only ever true after a code for [email] came back confirmed.
  final bool emailVerified;

  /// The day of the month his month starts on. 1 is the calendar month; any
  /// other day moves the boundary, so the period runs from this day in one
  /// month to the day before it in the next. Kept to 1-28 so every month,
  /// February included, has the day.
  final int monthStart;

  /// His picture, as base64 JPEG, kept with the profile so the header avatar
  /// survives a restart. Empty means no picture: the avatar shows his initial.
  final String avatar;

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
    lang: _str(j['lang'], 'en'),
    country: _str(j['country'], 'EG'),
    currency: _str(j['cur'], 'EGP'),
    theme: _str(j['theme'], 'dark'),
    accent: _str(j['accent'], 'indigo'),
    name: _str(j['name'], ''),
    email: _str(j['email'], ''),
    emailVerified: j['verified'] == true,
    monthStart: j['monthStart'] is num
        ? (j['monthStart'] as num).toInt().clamp(1, kMaxMonthStart)
        : 1,
    avatar: _str(j['avatar']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'lang': lang,
    'country': country,
    'cur': currency,
    'theme': theme,
    'accent': accent,
    'monthStart': monthStart,
    // A picture travels only when there is one: an empty key on every save
    // would be a change of the account's settings that he did not make, and the
    // save that changes nothing has to stay byte-identical.
    if (avatar.isNotEmpty) 'avatar': avatar,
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
    this.installments = const <Installment>[],
    this.month = '',
  });

  Settings settings;
  List<Entry> entries;
  List<Account> accounts;
  List<Category> categories;
  Map<String, double> budgets;
  List<Goal> goals;
  List<Bill> bills;

  /// Installment plans, each carrying the months it has already paid.
  List<Installment> installments;
  String month;

  /// The currency this device reports in: the default in Settings. Every total
  /// on the spending screens is in this currency only, so EGP is never added to
  /// USD. Accounts in another currency are shown apart, never folded in.
  String get defaultCurrency =>
      settings.currency.isEmpty ? 'EGP' : settings.currency;

  /// The currency an account is held in, falling back to the default for an
  /// account made before accounts carried one.
  String currencyOfAccount(String accountId) {
    for (final Account a in accounts) {
      if (a.id == accountId)
        return a.currency.isEmpty ? defaultCurrency : a.currency;
    }
    return defaultCurrency;
  }

  /// The other currencies his accounts hold, if any.
  List<String> get otherCurrencies {
    final Set<String> out = <String>{};
    for (final Account a in accounts) {
      final String cur = a.currency.isEmpty ? defaultCurrency : a.currency;
      if (cur != defaultCurrency) out.add(cur);
    }
    return out.toList()..sort();
  }

  /// The day his month starts on, held to a day every month has.
  int get monthStart => clampStartDay(settings.monthStart);

  /// Whether [e] falls inside the period named [month], which is the month he
  /// is looking at.
  bool inPeriod(String month, Entry e) =>
      periodKeyOfDate(e.date, monthStart) == month;

  /// The entries of the period he is looking at: no transfers, and only the
  /// currency every total on these screens is kept in.
  /// This period's rows in the currency the money is in. A display currency no
  /// account is held in used to empty this list, which zeroed the hero and hid
  /// the where-it-went block.
  bool _inCurrency(Entry e, String currency) =>
      currencyOfAccount(e.accountId) == currency;

  /// This period's entries filed against accounts held in [currency]. One
  /// place decides what a period holds, so every total built on it is in one
  /// currency and no figure crosses a currency boundary.
  List<Entry> _periodEntries(String currency) => entries
      .where(
        (Entry e) =>
            inPeriod(month, e) && !e.isTransfer && _inCurrency(e, currency),
      )
      .toList();

  List<Entry> get monthEntries => _periodEntries(moneyCurrency);

  /// Spending this period under a category that carries a budget, in a
  /// currency the budget screen is not counting. The budget is one currency,
  /// so this money is not folded into it - and it is not dropped in silence
  /// either: the screen names it.
  List<MapEntry<String, double>> get budgetSpendInOtherCurrencies {
    final Map<String, double> by = <String, double>{};
    for (final Entry e in entries) {
      if (!inPeriod(month, e) || e.isTransfer || e.isIncome) continue;
      final String cur = currencyOfAccount(e.accountId);
      if (cur == moneyCurrency) continue;
      if (!_underABudget(e.categoryId)) continue;
      by[cur] = (by[cur] ?? 0) + e.amount;
    }
    final List<MapEntry<String, double>> out = <MapEntry<String, double>>[
      for (final MapEntry<String, double> e in by.entries)
        if (e.value > 0.0001) e,
    ];
    out.sort(
      (MapEntry<String, double> a, MapEntry<String, double> b) =>
          b.value.compareTo(a.value),
    );
    return out;
  }

  /// The first and last day of the period he is looking at.
  DateTime get periodStart => periodStartOf(month, monthStart);
  DateTime get periodEnd => periodEndOf(month, monthStart);

  /// How many days that period holds, and where today sits inside it. A past
  /// period is finished, so every day of it has happened; a future one has had
  /// none. That is what keeps the daily average and the days left honest when
  /// he pages away from this month.
  int get daysInPeriod => periodLength(month, monthStart);

  int get daysElapsed {
    final DateTime now = DateTime.now();
    final String current = periodKeyOf(now, monthStart);
    if (month == current) {
      // Whole days between two calendar dates, not a wall-clock subtraction:
      // an hour lost to a clock change turned day 26 into day 25.
      final DateTime today = DateTime(now.year, now.month, now.day);
      final DateTime start = periodStart;
      final int d =
          DateTime(today.year, today.month, today.day)
              .difference(DateTime(start.year, start.month, start.day))
              .inDays +
          1;
      return d.clamp(1, daysInPeriod);
    }
    return month.compareTo(current) < 0 ? daysInPeriod : 0;
  }

  int get daysLeft => daysInPeriod - daysElapsed;

  /// The categories a budget can belong to: the leaves of the tree. A parent
  /// is a heading on the Budget screen, so giving one a limit as well would
  /// count the same money under the parent and under its children.
  List<Category> get leafCategories {
    final Set<String> parents = <String>{
      for (final Category c in categories)
        if (c.group.isNotEmpty) c.group,
    };
    return <Category>[
      for (final Category c in categories)
        if (!isIncomeId(c.id) && !parents.contains(c.id)) c,
    ];
  }

  /// The limits he set for this cycle, and what has gone against them. Both
  /// count only categories that exist and only money in the default currency,
  /// the same rules every other total on these screens uses, so the figure the
  /// Insights cell prints is the figure the Budget screen prints.
  double get budgetTotal {
    // Leaves only, so a limit left on a parent is not added on top of the
    // limits of its own children.
    final Set<String> leaves = <String>{
      for (final Category c in leafCategories) c.id,
    };
    double total = 0;
    budgets.forEach((String id, double limit) {
      if (limit <= 0) return;
      if (!leaves.contains(id)) return;
      total += limit;
    });
    return total;
  }

  /// What the budgeted money has cost so far. A row counts when its own
  /// category has a limit or when a category above it does: a limit set on Food
  /// covers what was spent on Groceries, otherwise a parent budget reads zero
  /// spent while the money is sitting under its own children.
  double get budgetSpent {
    double spent = 0;
    for (final Entry e in _periodEntries(moneyCurrency)) {
      if (e.isIncome) continue;
      if (!_underABudget(e.categoryId)) continue;
      spent += e.amount;
    }
    return spent;
  }

  /// What has been spent under one category, its own rows and its children's,
  /// in this period and in the default currency. The same rule [budgetSpent]
  /// counts by, so a report can name each budget without inventing a second
  /// arithmetic.
  double spentUnder(String categoryId) {
    if (categoryId.isEmpty) return 0;
    double spent = 0;
    for (final Entry e in _periodEntries(moneyCurrency)) {
      if (e.isIncome) continue;
      String id = e.categoryId;
      for (int guard = 0; guard < 8 && id.isNotEmpty; guard++) {
        if (id == categoryId) {
          spent += e.amount;
          break;
        }
        final Category? c = categoryOf(id);
        if (c == null) break;
        id = c.group;
      }
    }
    return spent;
  }

  /// Whether a category, or any category above it, carries a limit.
  bool _underABudget(String categoryId) {
    String id = categoryId;
    for (int guard = 0; guard < 8 && id.isNotEmpty; guard++) {
      if ((budgets[id] ?? 0) > 0) return true;
      final Category? c = categoryOf(id);
      if (c == null) return false;
      id = c.group;
    }
    return false;
  }

  /// The largest single payments of the cycle, biggest first. Transfers are not
  /// spending and are not here.
  /// The forecast: the day the money in this cycle runs out, at the rate he is
  /// actually spending it.
  ///
  /// Null when there is nothing honest to say - a cycle with no budget to
  /// forecast against, no spending at all, or fewer than three days that carry
  /// a real expense. A guessed date is worse than a card that is not there.
  ///
  /// Transfers and bank fees are not spending here, the same rule the biggest
  /// expenses use: a transfer moves money between his own pockets and a fee is
  /// charged by the bank, and counting either would say he spends more than he
  /// does.
  Runway? get runway {
    if (budgetTotal <= 0) return null;
    final DateTime now = DateTime.now();
    if (month != periodKeyOf(now, monthStart)) return null;
    final DateTime today = DateTime(now.year, now.month, now.day);

    final Set<String> days = <String>{};
    double spend = 0;
    for (final Entry e in _periodEntries(moneyCurrency)) {
      if (e.isIncome || isInternalTransfer(e)) continue;
      if (_isBankFee(e)) continue;
      days.add(e.date);
      spend += e.amount;
    }
    if (days.length < 3 || spend <= 0) return null;
    final double rate = spend / days.length;
    if (rate <= 0) return null;

    // What is left of the plan, less what is already promised to a bill before
    // the cycle ends: the money that is actually his to spend.
    final double left = budgetTotal - budgetSpent;
    final DateTime end = periodEnd;
    double promised = 0;
    for (final Bill b in bills) {
      if (b.paused || b.skippedMonth == month) continue;
      if (!b.activeIn(month)) continue;
      if (b.isPaidFor(month)) continue;
      if (b.accountId.isNotEmpty &&
          currencyOfAccount(b.accountId) != moneyCurrency)
        continue;
      final DateTime due = DateTime(end.year, end.month, b.day.clamp(1, 28));
      if (due.isBefore(today) || due.isAfter(end)) continue;
      promised += b.amount;
    }
    final double spendable = left - promised;
    if (spendable <= 0) {
      // Nothing left to pace: the money is already spoken for.
      return Runway(
        runOut: today,
        reachesEnd: false,
        daysShort: end.difference(today).inDays,
        dailyRate: rate,
        daysMeasured: days.length,
        safePerDay: 0,
        daysToEnd: calendarDaysBetween(today, end) + 1,
      );
    }
    final int daysOfMoney = (spendable / rate).floor();
    // A date, counted on the calendar: adding days as elapsed hours lands a day
    // early on the night the clocks go back, and this date is shown to him.
    final DateTime runOut = DateTime(
      today.year,
      today.month,
      today.day + daysOfMoney,
    );
    final bool reaches = !runOut.isBefore(end);
    return Runway(
      runOut: reaches ? end : runOut,
      reachesEnd: reaches,
      daysShort: reaches ? 0 : calendarDaysBetween(runOut, end),
      dailyRate: rate,
      daysMeasured: days.length,
      safePerDay: reaches
          ? spendable / (end.difference(today).inDays + 1)
          : 0,
      daysToEnd: end.difference(today).inDays + 1,
    );
  }

  /// A move between two of his own accounts.
  ///
  /// This - and only this - is set aside from the spending rate, the forecast
  /// and the biggest expenses, and from the category totals: it is not money
  /// spent, and counting it would make "Transfer" the largest category for a
  /// man who simply moved his own money. Money that arrived from someone else,
  /// or left to someone else, is income or spending even when its category is
  /// called Transfer, and it is counted.
  bool isInternalTransfer(Entry e) {
    if (!e.isTransfer) return false;
    if (e.toAccountId.isEmpty) return false;
    return accounts.any((Account a) => a.id == e.toAccountId);
  }

  /// A row the bank charged him, not money he spent at a shop.
  bool _isBankFee(Entry e) {
    if (e.merchant.trim().toLowerCase() == 'instapay fee') return true;
    final Category? c = categoryOf(e.categoryId);
    if (c == null) return false;
    final String n = '${c.en} ${c.ar}'.toLowerCase();
    return n.contains('bank fee') || n.contains('رسوم') || n.contains('مصاريف بنك');
  }

  List<Entry> biggestExpenses([int count = 3]) {
    // A transfer is money moved, not money spent, and a fee is charged by the
    // bank: neither belongs in a list of what he bought.
    final List<Entry> out = monthEntries
        .where(
          (Entry e) => !e.isIncome && !isInternalTransfer(e) && !_isBankFee(e),
        )
        .toList()
          ..sort((Entry a, Entry b) => b.amount.compareTo(a.amount));
    return out.take(count).toList();
  }

  /// Whether the over/under line under the balance has anything real to
  /// compare against. Spending money is not a failure: with no income recorded
  /// in the period and no budget set, there is nothing to be over, and a new
  /// account must not be greeted with "over by" on its first day.
  bool get overrunSpeaks => (income > 0 || budgetTotal > 0) && spent > income;

  /// What this period moved, split by the currency of the account each entry
  /// was filed against.
  ///
  /// A period can hold entries in more than one currency, and they are never
  /// added together: there is no rate here. The list of rows a screen draws is
  /// still one currency at a time, but the FIGURES must not pretend the others
  /// do not exist - a month with a 100 dollar expense in it is not a month with
  /// nothing spent.
  Map<String, double> get movementByCurrency {
    final Map<String, double> out = <String, double>{};
    for (final Entry e in entries) {
      if (!inPeriod(month, e) || e.isTransfer) continue;
      final String cur = currencyOfAccount(e.accountId);
      out[cur] = (out[cur] ?? 0) + (e.isIncome ? e.amount : -e.amount);
    }
    return out;
  }

  /// Spending this period, per currency, largest first.
  Map<String, double> get spentByCurrency {
    final Map<String, double> out = <String, double>{};
    for (final Entry e in entries) {
      if (!inPeriod(month, e) || e.isTransfer || e.isIncome) continue;
      final String cur = currencyOfAccount(e.accountId);
      out[cur] = (out[cur] ?? 0) + e.amount;
    }
    return out;
  }

  /// Income this period, per currency.
  Map<String, double> get incomeByCurrency {
    final Map<String, double> out = <String, double>{};
    for (final Entry e in entries) {
      if (!inPeriod(month, e) || e.isTransfer || !e.isIncome) continue;
      final String cur = currencyOfAccount(e.accountId);
      out[cur] = (out[cur] ?? 0) + e.amount;
    }
    return out;
  }

  /// Spending in currencies other than the money's, named on their own line so
  /// the screen never claims he spent nothing when he spent.
  List<MapEntry<String, double>> get otherCurrencySpend =>
      <MapEntry<String, double>>[
        for (final MapEntry<String, double> e in spentByCurrency.entries)
          if (e.key != moneyCurrency && e.value > 0.0001) e,
      ];

  double get income => incomeByCurrency[moneyCurrency] ?? 0;
  double get spent => spentByCurrency[moneyCurrency] ?? 0;
  double get balance => income - spent;

  /// The currency the money is actually in: the one he set when it holds
  /// anything, otherwise the one that holds the most. A display setting must
  /// never make money that exists read as zero, so the screens show the money's
  /// own currency and say which it is, rather than the empty total of a
  /// currency no account is held in.
  String get moneyCurrency {
    final Map<String, double> byCur = balanceByCurrency;
    if (byCur.isEmpty) return defaultCurrency;
    if (byCur.containsKey(defaultCurrency)) return defaultCurrency;
    String best = defaultCurrency;
    double bestValue = -1;
    for (final MapEntry<String, double> e in byCur.entries) {
      if (e.value.abs() > bestValue) {
        bestValue = e.value.abs();
        best = e.key;
      }
    }
    return best;
  }

  /// What one day came to: money in less money out, in [currency].
  ///
  /// A transfer between two of his own accounts is neither money in nor money
  /// out, so it never moves the figure, and a row held in another currency is
  /// not folded in - nothing on these screens adds EGP to USD. Null when the
  /// day holds no row in [currency] at all, so a header can stay silent
  /// instead of printing a zero that is not what the day was.
  double? dayNet(List<Entry> day, String currency) {
    double net = 0;
    bool any = false;
    for (final Entry e in day) {
      if (e.isTransfer) continue;
      if (currencyOfAccount(e.accountId) != currency) continue;
      net += e.isIncome ? e.amount : -e.amount;
      any = true;
    }
    return any ? net : null;
  }

  /// The headline on Accounts: the currency the money is in and what it comes
  /// to. Never the display currency's empty total while money exists in
  /// another one.
  MapEntry<String, double> get accountsHeadline =>
      MapEntry<String, double>(moneyCurrency, totalBalance);

  /// The currencies other than [moneyCurrency] that hold money, largest first,
  /// so a second currency is shown on its own line rather than folded in.
  List<MapEntry<String, double>> get otherMoneyCurrencies {
    final Map<String, double> byCur = balanceByCurrency;
    final String main = moneyCurrency;
    final List<MapEntry<String, double>> out = <MapEntry<String, double>>[
      for (final MapEntry<String, double> e in byCur.entries)
        if (e.key != main && e.value.abs() > 0.0001) e,
    ];
    out.sort(
      (MapEntry<String, double> a, MapEntry<String, double> b) =>
          b.value.abs().compareTo(a.value.abs()),
    );
    return out;
  }

  /// The balance in the currency the money is in. Money in another currency is
  /// not added to it; [balanceByCurrency] carries each one on its own.
  double get totalBalance => balanceByCurrency[moneyCurrency] ?? 0;

  /// Every currency's balance, kept apart. A transfer between two accounts in
  /// different currencies is left out rather than guessed at, because turning
  /// one into the other needs a rate this app does not have.
  Map<String, double> get balanceByCurrency {
    final Map<String, double> out = <String, double>{};
    for (final Account a in accounts) {
      if (isCardAccount(a.id)) continue; // a card is a debt, not a balance
      final String cur = a.currency.isEmpty ? defaultCurrency : a.currency;
      out[cur] = (out[cur] ?? 0) + a.opening;
    }
    for (final Entry e in entries) {
      final bool fromCard = isCardAccount(e.accountId);
      final bool toCard = isCardAccount(e.toAccountId);
      // A card is a debt, not a balance, so the leg of a transfer that touches
      // one is left out. The other leg is real money and is counted once.
      //
      // This used to skip the whole transfer when either end was a card, which
      // is how Home came to sit 1,500 above the accounts: a card repayment
      // leaves CIB and lands on the card, and because the destination was a
      // card nothing was ever subtracted from CIB. Accounts counted it, Home
      // did not, and the two screens disagreed about the same money.
      if (e.isTransfer) {
        if (fromCard && toCard) continue;
        if (fromCard) {
          // A cash advance: the debt grows and the destination really holds it.
          // Only when the two ends are one currency: a number never crosses a
          // currency boundary unconverted, and there is no rate here.
          if (currencyOfAccount(e.toAccountId) ==
              currencyOfAccount(e.accountId)) {
            final String into = currencyOfAccount(e.toAccountId);
            out[into] = (out[into] ?? 0) + e.amount;
          }
          continue;
        }
        final String cur = currencyOfAccount(e.accountId);
        if (!toCard) {
          // Between two accounts that both carry a balance: it moves, it does
          // not add - but only when the two ends are one currency. Across two
          // currencies the pounds still leave the account they left, and the
          // destination gets no invented figure.
          if (currencyOfAccount(e.toAccountId) == cur) continue;
        }
        out[cur] = (out[cur] ?? 0) - e.amount;
        continue;
      }
      if (fromCard) continue;
      final String cur = currencyOfAccount(e.accountId);
      if (e.type == 'in') out[cur] = (out[cur] ?? 0) + e.amount;
      if (e.type == 'out') out[cur] = (out[cur] ?? 0) - e.amount;
    }
    return out;
  }

  /// The currency a bill's amount is in: the currency of the account it is
  /// filed against, or the display currency when it has no account yet.
  ///
  /// A bill has no currency field of its own, and its amount is a bare number.
  /// The account it is linked to is what makes that number pounds or dollars,
  /// so paying it from an account in another currency would write one currency's
  /// figure into another currency's balance - which is how a 500 pound
  /// electricity bill once took a dollar account to -400.
  String currencyOfBill(Bill b) =>
      b.accountId.isEmpty ? moneyCurrency : currencyOfAccount(b.accountId);

  /// Bills summed by the currency their own account is in. A bill has no
  /// currency of its own and takes its account's, so a list can hold two
  /// currencies - and two are never added, because there is no rate here.
  Map<String, double> billsByCurrency(Iterable<Bill> bills) {
    final Map<String, double> out = <String, double>{};
    for (final Bill b in bills) {
      final String cur = currencyOfBill(b);
      out[cur] = (out[cur] ?? 0) + b.amount;
    }
    return out;
  }

  /// The accounts a bill can be paid from: those in its own currency.
  List<Account> accountsForBill(Bill b) =>
      accountsInCurrency(currencyOfBill(b));

  /// True when any entry is filed against this account, on either leg.
  ///
  /// It matters because an entry carries a number and no currency of its own:
  /// the account's currency is what makes that number pounds or dollars. So
  /// changing an account's currency once it holds entries would relabel every
  /// one of them - a 500 pound expense becoming a 500 dollar expense - with
  /// nothing said. An account with no entries is free to change.
  bool accountHasEntries(String id) =>
      entries.any((Entry e) => e.accountId == id || e.toAccountId == id);

  /// The accounts that hold [currency], the default currency included.
  ///
  /// A bank message is written in one currency, so the account it is filed into
  /// has to be in that currency: a CIB message is pounds, and filing it into a
  /// dollar account would put a pound figure in a dollar balance - the same
  /// corruption as a transfer across two currencies, arriving by another door.
  List<Account> accountsInCurrency(String currency) => <Account>[
    for (final Account a in accounts)
      if (currency.isEmpty || currencyOfAccount(a.id) == currency) a,
  ];

  /// The accounts a transfer from [fromAccountId] can reach.
  ///
  /// A transfer moves one number from one account to another and this app holds
  /// no exchange rate, so both ends have to be in one currency. Offering the
  /// others is how 200 pounds once arrived as 200 dollars: the number crossed
  /// the boundary unchanged and nothing said so.
  List<Account> transferTargets(String fromAccountId) {
    final String cur = currencyOfAccount(fromAccountId);
    return <Account>[
      for (final Account a in accounts)
        if (a.id != fromAccountId && currencyOfAccount(a.id) == cur) a,
    ];
  }

  /// One account's balance: what it opened with, plus what came in, minus what
  /// went out. A transfer leaves one account and lands in the other, so it
  /// moves each side once and never twice on the same side. Null when there is
  /// nothing to show yet - an account he has never used is not a zero.
  double? balanceOfAccount(Account a) {
    if (a.kind == 'card') return null; // a card is a debt, not a balance
    double v = a.opening;
    bool any = a.opening != 0;
    for (final Entry e in entries) {
      if (e.accountId == a.id) {
        if (e.type == 'in') {
          v += e.amount;
        } else {
          v -= e.amount; // an expense, and the side a transfer leaves
        }
        any = true;
      } else if (e.isTransfer && e.toAccountId == a.id) {
        // A number never crosses a currency boundary unconverted. A transfer
        // between two currencies has no rate to apply here, so its other leg is
        // not added: the alternative is 200 pounds arriving as 200 dollars.
        // The picker no longer offers such a transfer, and a row that predates
        // it must not quietly inflate a balance either.
        if (currencyOfAccount(e.accountId) == currencyOfAccount(a.id)) {
          v += e.amount;
          any = true;
        }
      }
    }
    return any ? v : null;
  }

  /// The accounts that carry a balance, in his order: a card is a debt and is
  /// shown on Accounts, not as a balance here.
  List<Account> get balanceAccounts =>
      accounts.where((Account a) => a.kind != 'card').toList();

  /// The account behind an id, or null when there is none.
  Account? accountOf(String id) {
    if (id.isEmpty) return null;
    for (final Account a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool isCardAccount(String id) => accountOf(id)?.kind == 'card';

  /// Which account a message names.
  ///
  /// Every key of every account is tried against the message. A key has to
  /// appear whole, as a digit run or as a word, so "482" never matches inside
  /// "4821" and "CIB" never matches inside "CIBC". The most specific key wins:
  /// digits beat words, and among equals the longer key wins. If two accounts
  /// are still level, the message is not guessed onto either of them.
  AccountMatch matchAccount(String text) {
    final String hay = text.toLowerCase();
    if (hay.trim().isEmpty) return const AccountMatch(null);
    int best = 0;
    Account? winner;
    bool tie = false;
    for (final Account a in accounts) {
      for (final String key in a.keys) {
        final int score = _keyScore(hay, key);
        if (score == 0) continue;
        if (score > best) {
          best = score;
          winner = a;
          tie = false;
        } else if (score == best && winner != null && winner.id != a.id) {
          tie = true;
        }
      }
    }
    if (tie) return const AccountMatch(null, ambiguous: true);
    // A match on a word two banks share is not a match. "الأهلي" alone is in
    // QNB Alahli and in the National Bank of Egypt, so the row goes in marked
    // for review instead of landing on whichever account scored higher.
    return AccountMatch(winner, weak: best <= _kWeakScore);
  }

  /// Words that name more than one bank in Egypt. "الأهلي" is in QNB Alahli
  /// and in the National Bank of Egypt; a message carrying it alone must not
  /// pick one of them.
  static const Set<String> _kWeakKeys = <String>{
    'alahli',
    'al ahli',
    'الأهلي',
    'الاهلي',
    'ahli',
  };

  /// The score a weak word gets: enough to name a candidate, never enough to
  /// beat a specific key.
  static const int _kWeakScore = 1;

  /// How strongly one key names an account in [hay], or 0 when it does not
  /// appear as a whole word or a whole digit run.
  static int _keyScore(String hay, String key) {
    final String k = key.trim().toLowerCase();
    if (k.isEmpty) return 0;
    final String escaped = RegExp.escape(k);
    if (RegExp(r'^\d+$').hasMatch(k)) {
      // Digits have to stand alone: a 3-digit key never matches inside a
      // 4-digit run.
      if (!RegExp('(?<!\\d)$escaped(?!\\d)').hasMatch(hay)) return 0;
      return 1000 + k.length; // a digit run beats a word, longer beats shorter
    }
    // A word character on either side means the key sits inside a longer word.
    final String wordish = r'[\w\u0600-\u06FF]';
    if (!RegExp('(?<!$wordish)$escaped(?!$wordish)').hasMatch(hay)) return 0;
    if (_kWeakKeys.contains(k)) return _kWeakScore;
    return k.length;
  }

  /// What a card owes right now: what it started owing, every spend on it, less
  /// every repayment. A repayment is money moved onto the card, so it is never
  /// income and never spending.
  double cardOwed(Account card) {
    double owed = card.opening;
    for (final Entry e in entries) {
      if (e.type == 'out' && e.accountId == card.id) owed += e.amount;
      if (e.type == 'in' && e.accountId == card.id)
        owed -= e.amount; // a refund
      if (e.type == 'xfer' && e.toAccountId == card.id) owed -= e.amount;
    }
    return owed;
  }

  /// What is left of the card's limit.
  double cardAvailable(Account card) => card.limit - cardOwed(card);

  /// The window a card gives unless he sets his own, counted the way the bank
  /// counts it: the day he bought is day 1, so the last day is the purchase day
  /// plus 54. Bought on 1 November, due 25 December.
  static const int cardGraceDays = 55;

  /// The window this card actually uses.
  int graceDaysOf(Account card) =>
      card.graceDays > 0 ? card.graceDays : cardGraceDays;

  static DateTime _dateOf(String date) {
    final List<String> p = date.split('-');
    if (p.length != 3) return DateTime.now();
    return DateTime(
      int.tryParse(p[0]) ?? 1970,
      int.tryParse(p[1]) ?? 1,
      int.tryParse(p[2]) ?? 1,
    );
  }

  /// Whole days between two calendar days, whatever the clocks did in between.
  ///
  /// `end.difference(today).inDays` is not that number: on the night the clocks
  /// go back the gap is 23 hours, and a 31-day month reads as 30.
  static int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  /// A date plus a window of [days], the first day counting as day 1.
  ///
  /// Counted on the calendar, not in elapsed hours. A window of 55 days from
  /// 1 October ends on 24 November, but 54 times 24 hours from 1 October lands
  /// on 23 November at 23:00, because the clocks went back on the way: the card
  /// screen and the Activity row would have named the wrong due date for every
  /// charge whose window crosses that night. Adding the days to the day of the
  /// month lets the calendar roll the month, and no clock can move a date.
  static DateTime dueFrom(String date, int days) {
    final DateTime d = _dateOf(date);
    return DateTime(
      d.year,
      d.month,
      d.day + (days < 1 ? cardGraceDays : days) - 1,
    );
  }

  /// When a charge on this card falls due: its own date plus the card's window.
  DateTime dueDateFor(Entry e, Account card) =>
      dueFrom(e.date, graceDaysOf(card));

  /// Every charge still owed on the card, oldest first, with its own due date.
  /// A repayment pays the oldest charge first, which is how a card works, so
  /// what is left over is what is really due and when.
  List<CardCharge> cardCharges(Account card) {
    final List<Entry> spends =
        entries
            .where((Entry e) => e.type == 'out' && e.accountId == card.id)
            .toList()
          ..sort((Entry a, Entry b) => a.date.compareTo(b.date));
    double paid = 0;
    for (final Entry e in entries) {
      if (e.type == 'xfer' && e.toAccountId == card.id) paid += e.amount;
      if (e.type == 'in' && e.accountId == card.id) paid += e.amount;
    }
    final List<CardCharge> out = <CardCharge>[];
    for (final Entry e in spends) {
      double left = e.amount;
      if (paid > 0) {
        final double take = paid >= left ? left : paid;
        left -= take;
        paid -= take;
      }
      if (left > 0.005)
        out.add(
          CardCharge(amount: left, due: dueFrom(e.date, graceDaysOf(card))),
        );
    }
    return out;
  }

  /// What is due on the card, and the first date something falls due. A card
  /// that still owes its opening balance has that debt due now, not on a date
  /// it never had.
  double cardDue(Account card) {
    final double charges = cardCharges(card)
        .fold<double>(0, (double a, CardCharge c) => a + c.amount);
    final double rest = cardOwed(card) - charges;
    return charges + (rest > 0.005 ? rest : 0);
  }

  /// How much of one charge on the card is still unpaid. Zero means a
  /// repayment has cleared it, which is a state he can see rather than only an
  /// arithmetic result: the charge keeps its own date and stays on the screen.
  double cardRemainingFor(Account card, Entry charge) {
    if (charge.type != 'out' || charge.accountId != card.id) return 0;
    // The card holds one currency, and a repayment only reduces what it owes
    // when it is in that currency: a figure from another one is not a payment
    // against this debt, it is a number with no rate behind it.
    final String cur = currencyOfAccount(card.id);
    bool sameCurrency(Entry e) => currencyOfAccount(e.accountId) == cur;
    final List<Entry> spends =
        entries
            .where(
              (Entry e) =>
                  e.type == 'out' && e.accountId == card.id && sameCurrency(e),
            )
            .toList()
          ..sort((Entry a, Entry b) => a.date.compareTo(b.date));
    double paid = 0;
    for (final Entry e in entries) {
      if (e.type == 'xfer' && e.toAccountId == card.id && sameCurrency(e)) {
        paid += e.amount;
      }
      if (e.type == 'in' && e.accountId == card.id) paid += e.amount;
    }
    for (final Entry e in spends) {
      double left = e.amount;
      if (paid > 0) {
        final double take = paid >= left ? left : paid;
        left -= take;
        paid -= take;
      }
      if (e.id == charge.id) return left < 0.005 ? 0 : left;
    }
    return 0;
  }

  DateTime? cardNextDue(Account card) {
    final List<CardCharge> charges = cardCharges(card);
    if (charges.isEmpty) return null;
    return charges.first.due;
  }

  /// True when part of what the card owes has no charge date behind it, so it
  /// is owed now rather than on a later day.
  bool cardDueNow(Account card) {
    final double charges = cardCharges(card)
        .fold<double>(0, (double a, CardCharge c) => a + c.amount);
    return cardOwed(card) - charges > 0.005;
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
    // Rolled up to the main category: "Where it went" answers where the money
    // went in his own words (Food, Home, Transport), not which of 106
    // sub-categories it landed in.
    final Map<String, double> byCat = <String, double>{};
    double other = 0;
    for (final Entry e in monthEntries) {
      if (e.isIncome) continue;
      final Category? main = mainOf(categoryOf(e.categoryId));
      if (main == null) {
        other += e.amount;
        continue;
      }
      byCat[main.id] = (byCat[main.id] ?? 0) + e.amount;
    }
    final List<MapEntry<String, double>> rows = <MapEntry<String, double>>[];
    byCat.forEach((String id, double v) {
      final Category? c = categoryOf(id);
      if (c == null) {
        other += v;
        return;
      }
      rows.add(MapEntry<String, double>(id, v));
    });
    rows.sort(
      (MapEntry<String, double> a, MapEntry<String, double> b) =>
          b.value.compareTo(a.value),
    );
    if (rows.length > max) {
      for (final MapEntry<String, double> e in rows.sublist(max - 1)) {
        other += e.value;
      }
      rows.removeRange(max - 1, rows.length);
    }
    if (other > 0) rows.add(MapEntry<String, double>(otherLabel, other));
    return rows;
  }

  /// The main categories, in the tree's own order. The income tree is left out
  /// because a spending screen never shows it.
  List<Category> get mainCategories =>
      categories
          .where((Category c) => c.isMain && !isIncomeTree(c))
          .toList();

  /// The sub-categories of one main category, in the tree's own order.
  List<Category> childrenOf(String mainId) =>
      categories.where((Category c) => c.group == mainId).toList();

  /// The main category a category sits under, or the category itself when it is
  /// already a main one.
  Category? mainOf(Category? c) {
    if (c == null) return null;
    return c.isMain ? c : categoryOf(c.group);
  }

  /// Spending this month grouped under its main category, largest first. The
  /// sub-categories are what an entry points at; this is the roll-up the
  /// spending screens read.
  List<MapEntry<Category, double>> get spendByMain {
    final Map<String, double> by = <String, double>{};
    for (final Entry e in monthEntries) {
      if (e.isIncome) continue;
      final Category? main = mainOf(categoryOf(e.categoryId));
      if (main == null) continue;
      by[main.id] = (by[main.id] ?? 0) + e.amount;
    }
    final List<MapEntry<Category, double>> rows = by.entries
        .map(
          (MapEntry<String, double> e) =>
              MapEntry<Category, double>(categoryOf(e.key)!, e.value),
        )
        .toList();
    rows.sort(
      (MapEntry<Category, double> a, MapEntry<Category, double> b) =>
          b.value.compareTo(a.value),
    );
    return rows;
  }

  /// Categories with spending this month, largest first.
  List<MapEntry<Category, double>> get ringSegments {
    final Map<String, double> byCat = <String, double>{};
    for (final Entry e in monthEntries) {
      if (e.isIncome) continue;
      byCat[e.categoryId] = (byCat[e.categoryId] ?? 0) + e.amount;
    }
    final List<MapEntry<Category, double>> rows =
        <MapEntry<Category, double>>[];
    byCat.forEach((String id, double v) {
      final Category? c = categoryOf(id);
      if (c != null) rows.add(MapEntry<Category, double>(c, v));
    });
    rows.sort(
      (MapEntry<Category, double> a, MapEntry<Category, double> b) =>
          b.value.compareTo(a.value),
    );
    return rows;
  }
}

/// A forecast, not a fact: where the cycle's money runs out at the rate he is
/// spending it. Every figure here is derived from rows he can open.
class Runway {
  const Runway({
    required this.runOut,
    required this.reachesEnd,
    required this.daysShort,
    required this.dailyRate,
    required this.daysMeasured,
    required this.safePerDay,
    required this.daysToEnd,
  });

  /// The day the money stops, or the last day of the cycle when it lasts.
  final DateTime runOut;

  /// Whether the money reaches the end of the cycle.
  final bool reachesEnd;

  /// How many days before the end it runs out. Zero when it lasts.
  final int daysShort;

  /// What he is spending a day, measured on his own rows.
  final double dailyRate;

  /// How many days carried an expense. Never fewer than three: below that the
  /// rate is not a rate.
  final int daysMeasured;

  /// What he can spend a day and still reach the end. Zero when it does not.
  final double safePerDay;

  /// Days from today to the last day of the cycle, today counted.
  final int daysToEnd;
}
