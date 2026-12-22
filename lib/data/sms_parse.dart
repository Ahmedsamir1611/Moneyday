/// Reading a bank's own message.
///
/// Nothing here knows a specific bank's template. A message is read for the
/// four things a transaction has: how much, which way, who was paid, and when.
/// The shape of the sentence around them changes from bank to bank and from
/// one template to the next, so the rules look for the *marks* a transaction
/// carries - a currency next to a number, a word that says money left or came
/// in, a card's last four, a date - rather than for any bank's wording.
///
/// A message that is only a code is never a transaction. It is recognised and
/// dropped before any of the reading happens, and its text is not kept.
library;

/// One reading of one message. [ok] is false when the message is not a
/// transaction or when something essential could not be read; [reason] says
/// which, in the words the held list shows.
class SmsReading {
  const SmsReading({
    required this.sender,
    required this.raw,
    this.ok = false,
    this.isOtp = false,
    this.amount = 0,
    this.currency = '',
    this.outgoing = true,
    this.merchant = '',
    this.last4 = '',
    this.bankName = '',
    this.isTransfer = false,
    this.when,
    this.receivedAt,
    this.reason = '',
    this.bodyKey = '',
  });

  final String sender;
  final String raw;

  /// The message's own words, folded: its identity. Two deliveries of one
  /// message share it; two different purchases do not.
  final String bodyKey;
  final bool ok;

  /// A code, not a transaction. Never stored, never listed, never shown.
  final bool isOtp;

  final double amount;
  final String currency;

  /// True when money left the account, false when it came in.
  final bool outgoing;

  /// The merchant or counterparty as the message named it, or empty.
  final String merchant;

  /// The card's last four digits when the message carries them, so two cards
  /// at one bank can be told apart.
  final String last4;

  /// The bank's name, read from the message, falling back to the sender.
  final String bankName;

  /// The message says the money was moved to or from a person or an account
  /// rather than spent at a shop: "IPN transfer sent", "transfer out",
  /// "transferred to", "تم تحويل". A transfer is not an expense, and filing it
  /// as one was the tenth defect he found.
  final bool isTransfer;

  final DateTime? when;

  /// When the message arrived, used only when the message itself carries no
  /// date, so a reading still has a moment to dedupe on.
  final DateTime? receivedAt;

  /// Why this message could not be read, in words for the held list.
  final String reason;

  /// The same transaction arriving twice - a bank's SMS and its app's
  /// notification, say - collapses on this. Amount, direction, card and the
  /// minute are enough: two different payments of the same amount on the same
  /// card in the same minute do not happen.
  String get dedupeKey {
    // The message's own identity, not the moment it was read: the same text
    // delivered twice is one message whatever the clock says, and two different
    // purchases stay two even when they share an amount, a card and a day -
    // their words differ, and the words are the identity.
    final String day = when == null
        ? ''
        : '${when!.year}-${when!.month}-${when!.day}';
    return '$amount|${outgoing ? 'out' : 'in'}|$last4|$day|$bodyKey';
  }
}

/// Currency marks a message might carry, with the code they mean.
const Map<String, String> _currencyMarks = <String, String>{
  'egp': 'EGP',
  'l.e': 'EGP',
  'le': 'EGP',
  'e£': 'EGP',
  'ج.م': 'EGP',
  'جنيه': 'EGP',
  'usd': 'USD',
  r'$': 'USD',
  'us\$': 'USD',
  'eur': 'EUR',
  '€': 'EUR',
  'gbp': 'GBP',
  '£': 'GBP',
  'sar': 'SAR',
  'ر.س': 'SAR',
  'aed': 'AED',
  'د.إ': 'AED',
  'kwd': 'KWD',
  'dhs': 'AED',
};

/// Words that say the money left. Matched case-insensitively, on word edges so
/// "paid" does not fire inside "unpaid".
final List<RegExp> _outWords = <RegExp>[
  RegExp(
    r'\b(purchase|payment|paid|pay|withdraw(?:al|n)?|withdrew|debit(?:ed)?|charged|spent|pos|atm|cash\s+out|transfer\s+out|sent)\b',
    caseSensitive: false,
  ),
  // Money moved to a named party, or spent at a named merchant. Both are
  // debits whatever the bank's sentence around them looks like, and both are
  // how a transfer or a card payment is actually written. The name has to be
  // a name: a capital letter, not a number, so "to your account" and
  // "at 19:40" do not fire.
  RegExp(r'\btransferred\b[^.]{0,40}?\bto\b', caseSensitive: false),
  RegExp(r"\bto\s+[A-Z][A-Za-z0-9&.'-]{1,}"),
  RegExp(r"\bat\s+[A-Z][A-Za-z0-9&.'-]{1,}"),
  RegExp(r'\bminus\b', caseSensitive: false),
  RegExp(r'(خصم|سحب|مسحوب|شراء|دفع|مدفوع|مدين|ناقص|تحويل\s+صادر|حوالة\s+صادرة)'),
  // Arabic writes a transfer out as "تم تحويل ... إلى" or "حولت ... إلى".
  RegExp(r'(تم\s+تحويل|حولت|تحويل\s+مبلغ)'),
  RegExp(r'\bإلى\s+[\u0600-\u06FF]{2,}'),
];

/// Words that say the money came in.
final List<RegExp> _inWords = <RegExp>[
  RegExp(
    r'\b(credit(?:ed)?|deposit(?:ed)?|received|refund(?:ed)?|salary|income|transfer\s+in|cash\s+in|reversal)\b',
    caseSensitive: false,
  ),
  // Money arriving from a named party.
  RegExp(r'\breceived\b[^.]{0,30}?\bfrom\b', caseSensitive: false),
  RegExp(r"\bfrom\s+[A-Z][A-Za-z0-9&.'-]{1,}"),
  RegExp(r'\bplus\b', caseSensitive: false),
  RegExp(
    r'(إيداع|ايداع|أضيف|اضيف|إضافة|اضافة|راتب|استلام|استلمت|دائن|تحويل\s+وارد|حوالة\s+واردة|مرتجع)',
  ),
  RegExp(r'(وارد\s+من|استلمت\s+من|من\s+[\u0600-\u06FF]{3,})'),
];

/// A message that is only a code. Kept as a rule rather than a bank's wording:
/// a code is digits, a word for a code, and a word about not sharing it, or a
/// code word next to a code and nothing that reads as money.
final List<RegExp> _otpSigns = <RegExp>[
  RegExp(
    r'\b(otp|one[\s-]?time|verification|verification\s+code|passcode|code)\b',
    caseSensitive: false,
  ),
  RegExp(r'(كود|رمز|التحقق|تحقق|للتأكيد|تأكيد)'),
];
final List<RegExp> _otpWarn = <RegExp>[
  RegExp(
    r'\b(do\s+not\s+share|never\s+share|do\s+not\s+disclose|confidential|expires?\s+in|valid\s+for)\b',
    caseSensitive: false,
  ),
  RegExp(r'(لا\s+تشارك|لا\s+تفصح|لا\s+تعطي|صالح\s+لمدة|ينتهي)'),
];
final RegExp _codeDigits = RegExp(r'\b\d{4,8}\b');

/// Bank names as they appear at the start of a message, longest first so
/// "Banque Misr" is not read as "Banque".
/// True when a sender looks like a bank or a wallet rather than a person: it
/// names one of the banks the reader already knows, or it is not a plain phone
/// number. Used to start the import list with the senders that matter instead
/// of an empty chooser.
bool looksLikeBankSender(String address) {
  final String a = address.trim().toUpperCase();
  if (a.isEmpty) return false;
  for (final String name in _bankNames) {
    if (name.toUpperCase().length >= 3 && a.contains(name.toUpperCase()))
      return true;
  }
  final String bare = a.replaceAll('+', '').replaceAll(' ', '');
  return RegExp(r'[A-Z]').hasMatch(bare);
}

const List<String> _bankNames = <String>[
  'Arab African International Bank',
  'Banque du Caire',
  'National Bank of Egypt',
  'Standard Chartered',
  'Bank of America',
  'Emirates NBD',
  'Credit Agricole',
  'Banque Misr',
  'Faisal Islamic Bank',
  'QNB Alahli',
  'QNB',
  'AlexBank',
  'Deutsche Bank',
  'Vodafone Cash',
  'Etisalat Cash',
  'Orange Cash',
  'InstaPay',
  'Barclays',
  'Revolut',
  'Monzo',
  'Telda',
  'CIB',
  'NBE',
  'HSBC',
  'ADCB',
  'ADIB',
  'AAIB',
  'Meeza',
  'Citi',
  'Chase',
  'Al Ahli',
  'Bank Misr',
  'البنك الأهلي المصري',
  'البنك العربي الأفريقي الدولي',
  'بنك القاهرة',
  'بنك الإسكندرية',
  'بنك مصر',
  'بنك فيصل الإسلامي',
  'كريدي أجريكول',
  'بنك الإمارات دبي الوطني',
  'مصرف أبو ظبي الإسلامي',
  'فودافون كاش',
  'اتصالات كاش',
  'انستاباي',
];

/// Senders that are a bank even when the body says nothing about the name.
const Map<String, String> _senderBanks = <String, String>{
  // The ids the banks send from, spelled as they arrive. Each one is a whole
  // id: "bankalahli" is the National Bank of Egypt's, and it is written here
  // rather than cut out of a longer run.
  'bankalahli': 'National Bank of Egypt',
  'bankalahly': 'National Bank of Egypt',
  'alahlibank': 'National Bank of Egypt',
  'nbeegypt': 'National Bank of Egypt',
  'qnbegypt': 'QNB Alahli',
  'cib': 'CIB',
  'nbe': 'National Bank of Egypt',
  'banquemisr': 'Banque Misr',
  'bm': 'Banque Misr',
  'qnb': 'QNB Alahli',
  'aaib': 'AAIB',
  'alexbank': 'AlexBank',
  'adib': 'ADIB',
  'hsbc': 'HSBC',
  'adcb': 'ADCB',
  'telda': 'Telda',
  'instapay': 'InstaPay',
  'vodafonecash': 'Vodafone Cash',
  'vf-cash': 'Vodafone Cash',
  'etisalat': 'Etisalat Cash',
};

/// Arabic-Indic digits, so a message written in them reads like any other.
String _latinDigits(String s) {
  const String eastern = '٠١٢٣٤٥٦٧٨٩';
  const String persian = '۰۱۲۳۴۵۶۷۸۹';
  final StringBuffer b = StringBuffer();
  for (final int rune in s.runes) {
    final String ch = String.fromCharCode(rune);
    final int e = eastern.indexOf(ch);
    final int p = persian.indexOf(ch);
    if (e >= 0) {
      b.write(e);
    } else if (p >= 0) {
      b.write(p);
    } else if (ch == '\u066B') {
      // The Arabic decimal separator. Without this, "١٢٣٫٤٥" was read as two
      // numbers and the amount came out as 45 - the part after the separator.
      b.write('.');
    } else if (ch == '\u066C') {
      // The Arabic thousands separator.
      b.write(',');
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

String _squeeze(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Reads one message. [sender] is the number or id it came from, [body] its
/// text, [now] the clock used when a message carries no date.
SmsReading parseSms(String sender, String body, {DateTime? now}) {
  final String raw = _squeeze(body);
  final String bodyKey = _bodyKeyOf(raw);
  final String text = _latinDigits(raw);
  final DateTime clock = now ?? DateTime.now();

  // A code is dropped before anything else looks at the message.
  final bool hasCodeWord = _otpSigns.any((RegExp r) => r.hasMatch(text));
  final bool hasWarn = _otpWarn.any((RegExp r) => r.hasMatch(text));
  final bool hasCode = _codeDigits.hasMatch(text);
  final bool looksLikeMoney = _amountOf(text) != null;
  if (hasCode && hasCodeWord && (hasWarn || !looksLikeMoney)) {
    // Nothing of the message is carried out of here except the fact that it
    // was a code.
    return SmsReading(sender: sender, raw: '', isOtp: true, reason: 'code');
  }

  final String bankName = _bankOf(sender, text);

  final _Amount? amount = _amountOf(text);
  if (amount == null) {
    return SmsReading(
      sender: sender,
      raw: raw,
      bankName: bankName,
      reason: 'no amount',
      bodyKey: bodyKey,
    );
  }

  final int out = _outWords.where((RegExp r) => r.hasMatch(text)).length;
  final int into = _inWords.where((RegExp r) => r.hasMatch(text)).length;
  if (out == 0 && into == 0) {
    return SmsReading(
      sender: sender,
      raw: raw,
      receivedAt: clock,
      bankName: bankName,
      amount: amount.value,
      currency: amount.currency,
      reason: 'no direction',
      bodyKey: bodyKey,
    );
  }

  final String merchant = _merchantOf(text);
  final bool transfer = _isTransfer(text);
  final String last4 = _last4Of(text);
  final DateTime? when = _dateOf(text, clock);

  return SmsReading(
    sender: sender,
    raw: raw,
    receivedAt: clock,
    ok: true,
    amount: amount.value,
    currency: amount.currency,
    // A message that says both - "payment received" on a card statement, say -
    // is read by which word comes first, because that is the sentence's own
    // order of events.
    outgoing:
        _signOf(text, amount) ??
        _directionOf(text) ??
        (out == 0
            ? false
            : (into == 0
                  ? true
                  : _firstOf(text, _outWords) < _firstOf(text, _inWords))),
    merchant: merchant,
    isTransfer: transfer,
    last4: last4,
    bankName: bankName,
    when: when,
    bodyKey: bodyKey,
  );
}

/// The words of a message, folded to the part that identifies it: case and
/// spacing do not make a new message.
String _bodyKeyOf(String raw) =>
    raw.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// One phrase that settles the direction: the verb together with what follows
/// it. Order matters - "payment received" is checked before "payment to".
class _DirRule {
  const _DirRule(this.pattern, this.outgoing);
  final RegExp pattern;
  final bool outgoing;
}

final List<_DirRule> _dirRules = <_DirRule>[
  // A debit is a debit: "خصم", "سحب", "مدين", "debited", "withdrawn" name money
  // leaving, and no other word in the same sentence turns that around. He found
  // a message with a debit word in it filed as money coming in.
  _DirRule(
    RegExp(
      r'\b(?:debited|withdrawn|withdrawal|deducted|charged|spent)\b|خصم|سحب|مدين|مسحوب',
      caseSensitive: false,
    ),
    true,
  ),
  // The words the wallets print instead of a sentence: "minus" and "plus".
  _DirRule(
    RegExp(r'\bminus\b|\bwithdrawn\b|ناقص', caseSensitive: false),
    true,
  ),
  _DirRule(
    RegExp(r'\bplus\b|إضافة|اضافة', caseSensitive: false),
    false,
  ),
  _DirRule(
    RegExp(r'\breceived\b[^.]{0,40}?\bfrom\b', caseSensitive: false),
    false,
  ),
  _DirRule(
    RegExp(r'\bpayment\s+(?:received|from)\b', caseSensitive: false),
    false,
  ),
  _DirRule(
    RegExp(
      r'\b(?:credited|deposited|refunded|reversal)\b',
      caseSensitive: false,
    ),
    false,
  ),
  _DirRule(
    RegExp(
      r'\b(?:cash\s+in|transfer\s+in|incoming\s+transfer)\b',
      caseSensitive: false,
    ),
    false,
  ),
  _DirRule(RegExp(r'\bsalary\b', caseSensitive: false), false),
  _DirRule(RegExp(r'\bpayment\s+(?:to|at|for)\b', caseSensitive: false), true),
  _DirRule(RegExp(r'\b(?:paid|pay)\s+(?:to|at)\b', caseSensitive: false), true),
  _DirRule(
    RegExp(
      r'\b(?:purchase|withdrew|withdrawal|debit(?:ed)?|charged|spent|pos|atm)\b',
      caseSensitive: false,
    ),
    true,
  ),
  _DirRule(RegExp(r'\b(?:transfer\s+out|sent)\b', caseSensitive: false), true),
  _DirRule(
    RegExp(
      r'(وارد\s+من|استلمت\s+من|إيداع|ايداع|أضيف|اضيف|إضافة|راتب|دائن|مرتجع)',
    ),
    false,
  ),
  _DirRule(RegExp(r'(خصم|سحب|دفع|مشتريات|تحويل\s+صادر|حوالة\s+صادرة)'), true),
];

/// The direction the sentence names, or null when it names none.
bool? _directionOf(String text) {
  for (final _DirRule r in _dirRules) {
    if (r.pattern.hasMatch(text)) return r.outgoing;
  }
  return null;
}

int _firstOf(String text, List<RegExp> rules) {
  int best = -1;
  for (final RegExp r in rules) {
    final Match? m = r.firstMatch(text);
    if (m == null) continue;
    if (best < 0 || m.start < best) best = m.start;
  }
  return best < 0 ? 1 << 30 : best;
}

class _Amount {
  const _Amount(this.value, this.currency, [this.start = -1, this.end = -1]);
  final double value;
  final String currency;

  /// Where the figure itself sits in the message, so the words around it - a
  /// balance, a trailing sign - can be read against it.
  final int start;
  final int end;
}

/// The first number that is marked as money: a currency before or after it.
/// A bare number is not enough - messages are full of dates, card digits and
/// reference numbers, and guessing which one is the amount is how a ledger
/// gets wrong numbers in it.
/// Every money figure in a message, in the order it is written.
///
/// A bank message often carries two: the transaction and the balance left after
/// it. Returning the first one found was wrong for a message that names the
/// balance first, and a figure glued to an account number was read as money:
/// "Salary to 014-328***-001 EGP 23,923.00" gave an amount of 1.00, taken from
/// the "001" on the end of the account.
List<_Amount> _amountsIn(String text) {
  final List<_Amount> found = <_Amount>[];
  for (final MapEntry<String, String> c in _currencyMarks.entries) {
    final String mark = RegExp.escape(c.key);
    // after: 450.00 EGP
    // The number is read whole or not at all: the pattern used to stop after
    // three digits, so 5000.00 was read as 500 and every fee on it was wrong.
    // It may not be the tail of something longer: a figure that follows a
    // hyphen, a star, a letter or another digit is part of a reference, not
    // money.
    final RegExp after = RegExp(
      '(?<![\\d.,*xX/-])(\\d{1,3}(?:[.,]\\d{3})+(?:[.,]\\d{1,2})?|\\d+(?:[.,]\\d{1,2})?)(?!\\d)\\s*$mark',
      caseSensitive: false,
    );
    for (final Match m in after.allMatches(text)) {
      final String num = m.group(1)!;
      final double? v = _toDouble(num);
      if (v != null) {
        found.add(_Amount(v, c.value, m.start, m.start + num.length));
      }
    }
    // before: EGP 450.00
    final RegExp before = RegExp(
      '$mark\\s*(\\d{1,3}(?:[.,]\\d{3})+(?:[.,]\\d{1,2})?|\\d+(?:[.,]\\d{1,2})?)(?!\\d)',
      caseSensitive: false,
    );
    for (final Match m in before.allMatches(text)) {
      final String num = m.group(1)!;
      final double? v = _toDouble(num);
      if (v != null) {
        found.add(_Amount(v, c.value, m.end - num.length, m.end));
      }
    }
  }
  found.sort((_Amount a, _Amount b) => a.start.compareTo(b.start));
  return found;
}

/// The words that make a figure a balance rather than the transaction.
final RegExp _balanceWords = RegExp(
  r'balance|bal\.|الرصيد|رصيد',
  caseSensitive: false,
);

/// Whether [a] is the balance the message reports rather than what it moved.
bool _isBalance(String text, _Amount a) {
  final int from = a.start - 42 < 0 ? 0 : a.start - 42;
  return _balanceWords.hasMatch(text.substring(from, a.start).toLowerCase());
}

/// The money the message actually moved.
///
/// A balance is not a transaction: "Your available balance is EGP 23,924.24"
/// comes after the figure that moved, and taking it logs the wrong money. The
/// balance is only used when it is the only figure there is, so a message that
/// reports nothing else still reads instead of being dropped.
_Amount? _amountOf(String text) {
  final List<_Amount> all = _amountsIn(text);
  if (all.isEmpty) return null;
  for (final _Amount a in all) {
    if (!_isBalance(text, a)) return a;
  }
  return all.first;
}

/// The sign written against the amount: "+" is money in, "-" is money out.
///
/// A bank that writes "EGP 23,923.00+" has said which way it went in one
/// character, and it outranks any word in the sentence.
bool? _signOf(String text, _Amount a) {
  if (a.end < 0 || a.end >= text.length) return null;
  int i = a.end;
  while (i < text.length && (text[i] == ' ' || text[i] == '\t')) {
    i++;
  }
  if (i >= text.length) return null;
  if (text[i] == '+') return false;
  if (text[i] == '-') return true;
  return null;
}

double? _toDouble(String s) {
  String cleaned = s.replaceAll(RegExp(r'\s'), '');
  // 1.234,56 is a thousand and a bit with a comma for the decimals: the dot
  // groups thousands there, so it is not a decimal point. Reading it the other
  // way gave 56.00 for one thousand two hundred and thirty four.
  final bool european = RegExp(r'^\d{1,3}(\.\d{3})+(,\d{1,2})?$')
      .hasMatch(cleaned);
  if (european) {
    cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
  } else {
    cleaned = cleaned.replaceAll(',', '');
  }
  final double? v = double.tryParse(cleaned);
  if (v == null || v <= 0) return null;
  // An amount no one pays is a misread, not a purchase: it is refused here so
  // the message is held for him to look at rather than written into the ledger.
  if (v > kMaxSmsAmount) return null;
  return v;
}

/// The largest amount a bank message is believed to carry. Above this it is a
/// misread number - a reference, a card number, a chain of digits.
const double kMaxSmsAmount = 100000000;

const Set<String> _notMerchants = <String>{
  'حسابك',
  'حساب',
  'بطاقتك',
  'البطاقة',
  'كارتك',
  'your account',
  'your card',
  'the account',
};

/// Words that name his own money rather than a shop. A merchant phrase that
/// runs into one of these stops there: "CARREFOUR ending 4417" is CARREFOUR,
/// and "حسابك عند اوبر" is اوبر.
const List<String> _ownMoneyWords = <String>[
  'حسابك',
  'حساب',
  'رصيدك',
  'رصيد',
  'محفظتك',
  'محفظة',
  'محفظ',
  'بطاقتك',
  'بطاقة',
  'بطاق',
  'كارتك',
  'كارت',
  'المنتهي',
  'المنتهية',
  'account',
  'acct',
  'card',
  'ending',
  'ends',
  'balance',
  'wallet',
  'your',
  'my',
  'his',
  'her',
  'their',
];

/// Connectors that can hang off the end of a merchant phrase once the account
/// wording after them is cut away: "طلبات من" is طلبات.
final RegExp _trailingConnector = RegExp(
  r'(?:\s+(?:من|في|لدى|عند|إلى|الى|على|عندك|on|with|using|for|at|to|from|by|via))+$',
  caseSensitive: false,
);

/// The merchant out of a message, or empty when the message names none.
///
/// The shape matters more than the words. Three things are true of every
/// message he showed us: a merchant marker (لدى, عند, at) outranks an account
/// marker (من, في, from); every candidate in the message is looked at, not just
/// the first; and a candidate that turns out to be his own account, card or
/// balance is cut away rather than returned, and the search carries on. What is
/// left after the cut is trimmed of the connector the account wording hung off.
String _merchantOf(String text) {
  // Markers in the order they earn trust: a merchant marker names a shop and
  // nothing else, so it is read before an account marker wherever it sits.
  // Each marker is matched on its own and the words after it are read from
  // there, so a candidate that turns out to be his account does not hide the
  // merchant further along the same message.
  // "PAYMOBS*AGORA Ven Purchase": the card processor's name, a star, then the
  // shop. Egyptian card messages carry the shop that way and nowhere else, so
  // the merchant markers below found nothing and the row was filed with no shop
  // at all - titled "Other", which told him nothing about where the money went.
  final Match? star = RegExp(
    r'\b[A-Z][A-Z0-9]{2,}\*([A-Za-z][A-Za-z0-9&.\-]{1,20})',
  ).firstMatch(text);
  if (star != null) {
    final String shop = star.group(1)!;
    if (!_notMerchants.contains(shop.toLowerCase())) return shop;
  }
  final List<RegExp> markers = <RegExp>[
    RegExp(r'(?:لدى|عند)\s+'),
    RegExp(r'\bat\s+', caseSensitive: false),
    RegExp(r'\b(?:to|from)\s+'),
    RegExp(r'(?:من|في)\s+'),
  ];
  for (final RegExp marker in markers) {
    for (final Match m in marker.allMatches(text)) {
      final int from = m.end;
      if (from >= text.length) continue;
      final int to = from + 40 < text.length ? from + 40 : text.length;
      final String tail = text.substring(from, to);
      // A named party after to/from is capitalised: "from Ahmed Samir".
      if (marker.pattern.contains('to|from') &&
          !RegExp(r'^[A-Z]').hasMatch(tail)) {
        continue;
      }
      final String v = _cutAtOwnMoney(tail);
      if (v.isEmpty) continue;
      if (_notMerchants.contains(v.toLowerCase())) continue;
      if (_looksLikeAccount(v)) continue;
      // The bank's own name is not a shop. The message has a bank field of its
      // own, and a row titled with the bank told him nothing about where the
      // money went.
      if (_bankOfText(v).isNotEmpty) continue;
      return v;
    }
  }
  // "Salary to 014-328***-001": what follows "to" is his own account, not a
  // shop, so the party named is the word before it. Without this the row had
  // no title at all on a message that says exactly what the money was.
  final Match? own = RegExp(
    r'(?<![A-Za-z0-9])([A-Za-z][A-Za-z&. ]{2,28}?)\s+(?:to|into)\s+\d{2,4}-\d{3}\*{2,}-\d{2,4}',
    caseSensitive: false,
  ).firstMatch(text);
  if (own != null) {
    final String v = own.group(1)!.trim();
    if (v.isNotEmpty &&
        !_notMerchants.contains(v.toLowerCase()) &&
        _bankOfText(v).isEmpty) {
      return v[0].toUpperCase() + v.substring(1);
    }
  }
  return '';
}

/// Whether the message moved money between accounts rather than spending it.
///
/// Only the message's own words decide: a transfer names a move (transfer,
/// IPN, تحويل, حوالة) and says which way it went. A message that says
/// "transfer" but never names a move is left alone, so a card purchase at a
/// shop called "Transfer" is still a purchase.
bool _isTransfer(String text) {
  final bool namesMove = RegExp(
    r'\b(?:transfer|transferred|ipn|instapay|remittance)\b',
    caseSensitive: false,
  ).hasMatch(text) ||
      RegExp(r'تحويل|حوالة|حولت').hasMatch(text);
  if (!namesMove) return false;
  // "transfer sent" and "sent ... transfer" are both the same statement.
  return RegExp(
        r'\b(?:sent|out|outgoing|to\b|withdrawn)\b',
        caseSensitive: false,
      ).hasMatch(text) ||
      RegExp(r'تم تحويل|حولت|إلى|الى').hasMatch(text) ||
      RegExp(r'\b(?:received|in|incoming)\b', caseSensitive: false).hasMatch(text);
}

/// Everything in [raw] up to the first word that names his own money or the
/// first digit, trimmed of punctuation and of the connector that introduced it.
String _cutAtOwnMoney(String raw) {
  final String squeezed = _squeeze(raw);
  final String lower = squeezed.toLowerCase();
  int cut = squeezed.length;
  for (final String w in _ownMoneyWords) {
    final int i = lower.indexOf(w);
    if (i >= 0 && i < cut) cut = i;
  }
  final Match? digit = RegExp(r'\d').firstMatch(squeezed);
  if (digit != null && digit.start < cut) cut = digit.start;
  final Match? stop = RegExp(r'[.,;،\n]').firstMatch(squeezed);
  if (stop != null && stop.start < cut) cut = stop.start;
  String v = squeezed.substring(0, cut).trim();
  // Trim twice: "طلبات من حسابك" cuts to "طلبات من ", and the connector only
  // comes off once the space after it is gone.
  for (int i = 0; i < 3; i++) {
    final String next = v
        .replaceAll(_trailingConnector, '')
        .replaceAll(RegExp(r'^[-\s:،.,]+|[-\s:،.,]+$'), '');
    if (next == v) break;
    v = next;
  }
  return _squeeze(v);
}

/// True when what is left is his own account or card rather than a shop. The
/// cut above should already have removed these; this is the guard that keeps a
/// message with no merchant at all from producing one.
bool _looksLikeAccount(String v) {
  final String s = v.toLowerCase();
  if (RegExp(
    r'حساب|كارت|بطاق|رصيد|محفظ|المنتهي|المنتهية|account|acct|card|ending|balance|wallet',
  ).hasMatch(s)) {
    return true;
  }
  // Bare digits, or a value that is only its last four, is an account number.
  return RegExp(r'^[\d\s*•x-]+$').hasMatch(s);
}

String _last4Of(String text) {
  // 014-328***-001: an account written the way the bank writes it, with the
  // middle hidden. Its last segment is the only key the message carries, so it
  // is what a matching account is found by. Read before the card rules, which
  // would find nothing here.
  final Match? masked = RegExp(
    r'\b\d{2,4}-\d{3}\*{2,}-(\d{2,4})\b',
  ).firstMatch(text);
  if (masked != null) return masked.group(1)!;
  // "IPN transfer sent ... from 1153": the wallet prints the account the money
  // left as a bare number after "from", and never the one it went to. That
  // number is the only key the message carries, and without it an outgoing
  // transfer from his own account has no account to be filed on.
  final Match? source = RegExp(
    r'\bfrom\s+(\d{3,4})\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (source != null) return source.group(1)!;
  final List<RegExp> rules = <RegExp>[
    RegExp(
      r'(?:card|acct|account|a/c|حساب|كارت|بطاقة)[^\d]{0,20}(\d{4})\b',
      caseSensitive: false,
    ),
    RegExp(r'[*x•]{2,}\s*(\d{4})\b'),
    RegExp(
      r'(?:ending|ends|ينتهي|تنتهي)[^\d]{0,10}(\d{4})\b',
      caseSensitive: false,
    ),
  ];
  for (final RegExp r in rules) {
    final Match? m = r.firstMatch(text);
    if (m != null) return m.group(1)!;
  }
  return '';
}

DateTime? _dateOf(String text, DateTime now) {
  final List<RegExp> rules = <RegExp>[
    RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{4})\b'),
    RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2})\b'),
    RegExp(
      r'\b(\d{1,2})\s+(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*(\d{4})?\b',
      caseSensitive: false,
    ),
  ];
  // 22DEC26: the day, the month's name and the year, run together with no
  // spaces. It matched none of the rules below, so a message that carries its
  // own date was dated by the day it was read.
  final Match? compact = RegExp(
    r'\b(\d{1,2})(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)(\d{2,4})\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (compact != null) {
    const List<String> months = <String>[
      'jan',
      'feb',
      'mar',
      'apr',
      'may',
      'jun',
      'jul',
      'aug',
      'sep',
      'oct',
      'nov',
      'dec',
    ];
    final int m =
        months.indexOf(compact.group(2)!.toLowerCase().substring(0, 3)) + 1;
    final int raw = int.parse(compact.group(3)!);
    return _date(
      int.parse(compact.group(1)!),
      m,
      compact.group(3)!.length <= 2 ? 2000 + raw : raw,
    );
  }
  final Match? a = rules[0].firstMatch(text);
  if (a != null) {
    return _dateEither(
      int.parse(a.group(1)!),
      int.parse(a.group(2)!),
      int.parse(a.group(3)!),
    );
  }
  final Match? b = rules[1].firstMatch(text);
  if (b != null) {
    return _dateEither(
      int.parse(b.group(1)!),
      int.parse(b.group(2)!),
      2000 + int.parse(b.group(3)!),
    );
  }
  final Match? c = rules[2].firstMatch(text);
  if (c != null) {
    const List<String> months = <String>[
      'jan',
      'feb',
      'mar',
      'apr',
      'may',
      'jun',
      'jul',
      'aug',
      'sep',
      'oct',
      'nov',
      'dec',
    ];
    final int m = months.indexOf(c.group(2)!.toLowerCase().substring(0, 3)) + 1;
    final int y = c.group(3) == null ? now.year : int.parse(c.group(3)!);
    return _date(int.parse(c.group(1)!), m, y);
  }
  return null;
}

/// A two-number date read in whichever order the numbers allow. 05/13/2026 can
/// only be May 13th, and 31/02/2026 is not a date at all.
DateTime? _dateEither(int first, int second, int y) {
  if (first > 12 && second <= 12) return _date(first, second, y); // day first
  if (second > 12 && first <= 12) return _date(second, first, y); // month first
  return _date(first, second, y); // both could be days: the day comes first
}

DateTime? _date(int d, int m, int y) {
  if (d < 1 || d > 31 || m < 1 || m > 12 || y < 2000 || y > 2100) return null;
  final DateTime v = DateTime(y, m, d);
  if (v.day != d || v.month != m) return null;
  return v;
}

/// The bank's name: the one it signed the message with, else the one its
/// sender id is known by, else the sender itself, which is still a name he can
/// correct in the app.
String _bankOf(String sender, String text) {
  // The sender decides first. A message that names another bank in its own
  // words - an ATM, a transfer - is still the sender's message, and the sender
  // is the one thing that cannot be misread.
  final String key = sender.toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '');
  final String bySender = _bankOfSender(key);
  if (bySender.isNotEmpty) return bySender;
  // Then the name the message signs itself with, as the whole name it wrote:
  // "Bank alahli" and "QNB Egypt" are names, and a name is matched whole. A
  // word is never cut out of a longer run to find one, which is the same rule
  // that keeps q-nbe-gypt from being the National Bank of Egypt.
  final String byText = _bankOfText(text);
  if (byText.isNotEmpty) return byText;
  // Nothing was confirmed, so there is no bank. The row still says who wrote
  // it, and it goes to him for review rather than being filed under a guess.
  return '';
}

/// The bank a message names in its own words, whole name only.
String _bankOfText(String text) {
  final List<MapEntry<String, String>> aliases = _bankAliases.entries.toList()
    ..sort((MapEntry<String, String> a, MapEntry<String, String> b) =>
        b.key.length.compareTo(a.key.length));
  for (final MapEntry<String, String> e in aliases) {
    if (_wholePhrase(text, e.key)) return e.value;
  }
  for (final String name in _bankNames) {
    if (_wholePhrase(text, name)) return name;
  }
  return '';
}

/// Whether [text] carries [phrase] as whole words, with any spacing between
/// them: "Bank  alahli" and "bank alahli" are the same name.
bool _wholePhrase(String text, String phrase) {
  final String body = phrase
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

/// The names a bank signs a message with, other than the one it is stored
/// under. Whole phrases only, longest first, so "QNB Alahli" is QNB's own name
/// and never read as the National Bank of Egypt.
const Map<String, String> _bankAliases = <String, String>{
  'bank alahli': 'National Bank of Egypt',
  'bank al ahli': 'National Bank of Egypt',
  'al ahli bank': 'National Bank of Egypt',
  'alahli bank': 'National Bank of Egypt',
  'national bank of egypt': 'National Bank of Egypt',
  'nbe egypt': 'National Bank of Egypt',
  'qnb alahli': 'QNB Alahli',
  'qnb al ahli': 'QNB Alahli',
  'qnb egypt': 'QNB Alahli',
  'cib egypt': 'CIB',
  'banque du caire': 'Banque du Caire',
  'bank of alexandria': 'AlexBank',
};

/// Which bank a sender id belongs to, by whole tokens only.
///
/// A three-letter code matched anywhere inside a longer run is how
/// "qnbegypt" - QNB's own sender id - was read as the National Bank of Egypt:
/// q-nbe-gypt carries "nbe" in the middle of it. Exact first, then the id
/// starting with the code, then the code as a whole run between separators.
/// A bare substring is never a match.
String _bankOfSender(String key) {
  if (key.isEmpty) return '';
  // The whole id.
  for (final MapEntry<String, String> e in _senderBanks.entries) {
    if (key == e.key) return e.value;
  }
  // The id starting with a code: "qnbegypt" is QNB's, and the longest code
  // that starts it wins. Nothing matches in the middle of an id, which is how
  // q-nbe-gypt was read as the National Bank of Egypt.
  String best = '';
  String found = '';
  for (final MapEntry<String, String> e in _senderBanks.entries) {
    if (key.startsWith(e.key) && e.key.length > best.length) {
      best = e.key;
      found = e.value;
    }
  }
  if (found.isNotEmpty) return found;
  // A long code sitting at the end of an id, after a separator.
  for (final MapEntry<String, String> e in _senderBanks.entries) {
    if (e.key.length < 5) continue;
    if (key.endsWith('-${e.key}')) return e.value;
  }
  return '';
}
