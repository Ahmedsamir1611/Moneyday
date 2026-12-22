/// The automation's own model, one entry per bank rather than per account.
///
/// This is the shape the web automation page works in: a bank knows the
/// senders it accepts, the bank apps on the phone it may read, the rules he
/// taught it, whether each of its two sources is on, and which account its
/// money goes into. A bank with no account yet is still a bank, and says so.
library;

class AutoRule {
  const AutoRule({
    required this.text,
    required this.dir,
    this.en = '',
    this.ar = '',
  });

  /// The shape he taught, as it is shown back to him.
  final String text;

  /// -1 money out, 1 money in, 0 not settled.
  final int dir;

  final String en;
  final String ar;

  String label(bool useAr) =>
      useAr && ar.isNotEmpty ? ar : (en.isNotEmpty ? en : text);

  Map<String, dynamic> toJson() => <String, dynamic>{
    't': text,
    'd': dir,
    'en': en,
    'ar': ar,
  };

  static AutoRule fromJson(Map<String, dynamic> j) => AutoRule(
    text: '${j['t'] ?? ''}',
    dir: (j['d'] as num?)?.toInt() ?? 0,
    en: '${j['en'] ?? ''}',
    ar: '${j['ar'] ?? ''}',
  );
}

/// How a bank's account link stands. The page says which of these it is instead
/// of silently writing nowhere.
enum AutoLink { ok, none, missing, ambiguous }

class AutoBank {
  AutoBank({
    required this.id,
    this.en = '',
    this.ar = '',
    List<String>? senders,
    List<String>? pkgs,
    List<AutoRule>? rules,
    this.sms = true,
    this.notif = false,
    this.accountId = '',
  }) : senders = senders ?? <String>[],
       pkgs = pkgs ?? <String>[],
       rules = rules ?? <AutoRule>[];

  /// The catalog id (`hsbc`, `qnb`), or `custom:<slug>` for one he typed.
  final String id;
  String en;
  String ar;

  /// The sender ids this bank accepts, as the phone shows them.
  final List<String> senders;

  /// The bank app packages on this phone that it may read.
  final List<String> pkgs;

  final List<AutoRule> rules;

  bool sms;
  bool notif;

  /// The account its money goes into, empty when nothing is linked.
  String accountId;

  String name(bool useAr) =>
      useAr && ar.isNotEmpty ? ar : (en.isNotEmpty ? en : id);

  bool accepts(String sender) {
    final String s = _norm(sender);
    final String raw = sender.toLowerCase();
    for (final String k in senders) {
      final String n = _norm(k);
      if (n == s) return true;
      // "QNB EGYPT" is the bank "QNB" with the country after it. The phone
      // names the sender in full and the bank was saved short, so the message
      // was not claimed by any bank at all - and a message no bank claims has
      // no account to go to, which is how an outgoing transfer with a clear
      // amount ended up asking him a question instead of being recorded.
      // Matched as a whole word, never as a piece of another name.
      if (n.length >= 3 &&
          RegExp(
            '(^|[^a-z0-9\u0600-\u06FF])'
            '${RegExp.escape(k.toLowerCase())}'
            r'($|[^a-z0-9؀-ۿ])',
          ).hasMatch(raw)) {
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'en': en,
    'ar': ar,
    'senders': senders,
    'pkgs': pkgs,
    'rules': rules.map((AutoRule r) => r.toJson()).toList(),
    'sms': sms,
    'notif': notif,
    'acct': accountId,
  };

  static AutoBank fromJson(Map<String, dynamic> j) => AutoBank(
    id: '${j['id'] ?? ''}',
    en: '${j['en'] ?? ''}',
    ar: '${j['ar'] ?? ''}',
    senders: <String>[
      ...?(j['senders'] as List<dynamic>?)?.map((dynamic e) => '$e'),
    ],
    pkgs: <String>[...?(j['pkgs'] as List<dynamic>?)?.map((dynamic e) => '$e')],
    rules: <AutoRule>[
      ...?(j['rules'] as List<dynamic>?)?.map(
        (dynamic e) => AutoRule.fromJson(
          Map<String, dynamic>.from(e as Map<dynamic, dynamic>),
        ),
      ),
    ],
    sms: j['sms'] != false,
    notif: j['notif'] == true,
    accountId: '${j['acct'] ?? ''}',
  );
}

/// Every bank the automation knows, and the lookups the page and the reader
/// both need.
class AutoBook {
  AutoBook([List<AutoBank>? banks]) : banks = banks ?? <AutoBank>[];

  final List<AutoBank> banks;

  bool get isEmpty => banks.isEmpty;

  AutoBank? byId(String id) {
    for (final AutoBank b in banks) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// The bank that accepts this sender, if any. Matching is on the normalised
  /// sender id, so `+201234` and `201234` are one sender.
  AutoBank? forSender(String sender) {
    for (final AutoBank b in banks) {
      if (b.accepts(sender)) return b;
    }
    return null;
  }

  /// The bank a message belongs to, by its sender first and then by a name the
  /// message carries.
  AutoBank? forMessage(String sender, String body) {
    final AutoBank? bySender = forSender(sender);
    if (bySender != null) return bySender;
    final String hay = _norm(body);
    for (final AutoBank b in banks) {
      for (final String n in <String>[b.en, b.ar]) {
        final String needle = _norm(n);
        if (needle.length >= 3 && hay.contains(needle)) return b;
      }
    }
    return null;
  }

  /// Adds the bank if it is new, and returns the one now in the list.
  AutoBank ensure(String id, {String en = '', String ar = ''}) {
    final AutoBank? have = byId(id);
    if (have != null) {
      if (have.en.isEmpty && en.isNotEmpty) have.en = en;
      if (have.ar.isEmpty && ar.isNotEmpty) have.ar = ar;
      return have;
    }
    final AutoBank b = AutoBank(id: id, en: en, ar: ar);
    banks.add(b);
    return b;
  }

  void remove(String id) => banks.removeWhere((AutoBank b) => b.id == id);

  /// Teaches a rule once: the same text twice is still one rule.
  void learn(String id, AutoRule rule) {
    final AutoBank? b = byId(id);
    if (b == null) return;
    if (b.rules.any((AutoRule r) => r.text == rule.text && r.dir == rule.dir))
      return;
    b.rules.add(rule);
  }

  List<Map<String, dynamic>> toJson() =>
      banks.map((AutoBank b) => b.toJson()).toList();

  static AutoBook fromJson(dynamic raw) {
    if (raw is List) {
      return AutoBook(<AutoBank>[
        for (final dynamic e in raw)
          if (e is Map) AutoBank.fromJson(Map<String, dynamic>.from(e)),
      ]);
    }
    return AutoBook();
  }
}

/// The shape of a message: its words kept, its numbers folded away, so a rule
/// taught on "purchase of EGP 240.00 at SHOP" also answers the same bank's
/// "purchase of EGP 75.00 at UBER".
String ruleShape(String body) {
  final String flat = body.toLowerCase().replaceAll(RegExp(r'[\r\n\t]+'), ' ');
  final String noDigits = flat.replaceAll(RegExp(r'\d+'), '#');
  final String tight = noDigits.replaceAll(RegExp(r'\s+'), ' ').trim();
  return tight.length > 90 ? tight.substring(0, 90) : tight;
}

String _norm(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]'), '');
