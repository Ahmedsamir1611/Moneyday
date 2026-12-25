/// The automation's memory: which senders it has learned, which account each
/// one writes into, and which messages it could not read.
///
/// The accounts list and this file are one model seen from two places. A
/// sender the app has never seen makes an account here, named from the
/// message; that account then shows up in Accounts like any other. When he
/// renames it there, [SmsSource.named] turns on and no later message is
/// allowed to rename it again.
library;

/// One message the phone handed us, with the two things this app decides about
/// it: whether it is only a one-time code, and what it looks like as a payment.
class SmsMessage {
  const SmsMessage({
    required this.address,
    required this.body,
    required this.date,
    required this.isOtpOnly,
    this.amount,
  });
  final String address;
  final String body;
  final DateTime date;

  /// A message that carries a code and no money. It is dropped before anything
  /// else happens to it: never queued, never stored, never shown.
  final bool isOtpOnly;
  final double? amount;

  bool get readable => amount != null && !isOtpOnly;
}

/// One sender the app writes from.
class SmsSource {
  SmsSource({
    required this.sender,
    required this.accountId,
    required this.name,
    this.named = false,
    this.currency = '',
    this.learnedOutgoing,
    this.lastSeen,
    this.written = 0,
    this.created = false,
    this.ignored = false,
  });

  /// The sender as the phone names it, folded to lowercase letters and digits.
  final String sender;

  /// The account every message from this sender writes into.
  String accountId;

  /// The name shown for the account. Read from the message at first; after he
  /// renames it, this is his name and it stays.
  String name;

  /// True once he has named this account himself. While it is false a later
  /// message may improve the name; once it is true nothing does.
  bool named;

  /// The last currency this sender's messages carried.
  String currency;

  /// The direction he taught for a message that carried an amount but no word
  /// saying which way the money went. Null until he teaches one.
  bool? learnedOutgoing;

  DateTime? lastSeen;

  /// How many messages from this sender became entries.
  int written;

  /// True when the automation made this account because the sender was new.
  /// An account he added himself and a sender started writing into keeps it
  /// false, so the screen never says it made something it did not.
  bool created;

  /// He told the app to stop reading this sender. Its waiting messages are
  /// dropped and later ones are skipped without being held or written: an
  /// advert or a prize text is not something to teach a rule to.
  bool ignored;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sender': sender,
    'account': accountId,
    'name': name,
    'named': named,
    if (currency.isNotEmpty) 'cur': currency,
    if (learnedOutgoing != null) 'out': learnedOutgoing,
    if (lastSeen != null) 'seen': lastSeen!.toIso8601String(),
    'written': written,
    if (created) 'created': true,
    if (ignored) 'ignored': true,
  };

  factory SmsSource.fromJson(Map<String, dynamic> j) => SmsSource(
    sender: '${j['sender'] ?? ''}',
    accountId: '${j['account'] ?? ''}',
    name: '${j['name'] ?? ''}',
    named: j['named'] == true,
    currency: '${j['cur'] ?? ''}',
    learnedOutgoing: j['out'] is bool ? j['out'] as bool : null,
    lastSeen: DateTime.tryParse('${j['seen'] ?? ''}'),
    written: (j['written'] is num) ? (j['written'] as num).toInt() : 0,
    created: j['created'] == true,
    ignored: j['ignored'] == true,
  );
}

/// A message the app could not read, waiting for him to teach it.
class HeldSms {
  HeldSms({
    required this.id,
    required this.sender,
    required this.body,
    required this.at,
    required this.reason,
    this.amount = 0,
    this.currency = '',
    this.merchant = '',
  });

  final String id;
  final String sender;
  final String body;
  final DateTime at;

  /// Why it could not be read, as the reader's own words: 'no amount' or
  /// 'no direction'.
  final String reason;

  /// What the reader did manage, so the teach sheet can start from it rather
  /// than from an empty form.
  final double amount;
  final String currency;
  final String merchant;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'sender': sender,
    'body': body,
    'at': at.toIso8601String(),
    'reason': reason,
    if (amount > 0) 'a': amount,
    if (currency.isNotEmpty) 'cur': currency,
    if (merchant.isNotEmpty) 'm': merchant,
  };

  factory HeldSms.fromJson(Map<String, dynamic> j) => HeldSms(
    id: '${j['id'] ?? ''}',
    sender: '${j['sender'] ?? ''}',
    body: '${j['body'] ?? ''}',
    at: DateTime.tryParse('${j['at'] ?? ''}') ?? DateTime(1970),
    reason: '${j['reason'] ?? ''}',
    amount: (j['a'] is num) ? (j['a'] as num).toDouble() : 0,
    currency: '${j['cur'] ?? ''}',
    merchant: '${j['m'] ?? ''}',
  );
}

/// The sender as a key: letters, digits and the marks an address carries, so
/// "CIB" and "cib" are one sender and a phone number keeps its shape.
String senderKey(String address) =>
    address.toLowerCase().replaceAll(RegExp(r'[^a-z0-9+@._-]'), '');

class SmsLedger {
  final List<SmsSource> sources = <SmsSource>[];
  final List<HeldSms> held = <HeldSms>[];

  /// One message's reading, keyed by its dedupe key, to the entry it became.
  /// A second message carrying the same transaction finds this and is
  /// collapsed into the entry rather than written twice.
  ///
  /// The value is the entry's id as text, because an id is a uuid now. A key
  /// with an empty value means the message was booked and the entry is no
  /// longer here: the message is still not news, so it is not booked again.
  final Map<String, String> written = <String, String>{};

  /// How many messages collapsed into each entry, so the page can say a
  /// purchase arrived from two sources.
  final Map<String, int> collapsed = <String, int>{};

  /// When the automation was armed. A message dated before this is history,
  /// not news: it belongs in the import list for him to choose from, never in
  /// the ledger on its own. Null until the first ingest arms it.
  DateTime? armedAt;

  /// Reference number to the entry it became, so a message that carries a ref
  /// is matched on it before the looser date/amount/account shape.
  final Map<String, String> refs = <String, String>{};

  /// The reference each written entry came from, so a later message carrying a
  /// different reference is never mistaken for the same purchase.
  final Map<String, String> refOf = <String, String>{};

  /// Rows that landed without a confirmed account and wait for him to say
  /// where they belong.
  ///
  /// The row used to carry this in its `source` column, and the table allows
  /// only `''` or `'sms'` there: the detail was refused with the whole row, and
  /// once the source was cut down to what the column takes, the flag would be
  /// gone the next time the row was read from the account. It lives here
  /// instead, in the same jsonb the rules already travel in, so it survives a
  /// reload and needs no change to the table.
  final Set<String> review = <String>{};

  /// Messages he cleared off the review list himself, by their transaction key.
  ///
  /// Deleting the row is not enough on its own: the message is still in the
  /// inbox, and the next read would write it again as a new row - which is
  /// exactly what he saw, a row that kept coming back after he removed it. A
  /// dismissal is his decision about the message, so it is remembered here,
  /// beside the marks of what was written, and it travels with the rest of the
  /// rules in the profile.
  final Set<String> dismissed = <String>{};

  SmsSource? forSender(String address) {
    final String k = senderKey(address);
    for (final SmsSource s in sources) {
      if (s.sender == k) return s;
    }
    return null;
  }

  SmsSource? forAccount(String accountId) {
    for (final SmsSource s in sources) {
      if (s.accountId == accountId) return s;
    }
    return null;
  }

  bool writesInto(String accountId) => forAccount(accountId) != null;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sources': <Map<String, dynamic>>[
      for (final SmsSource s in sources) s.toJson(),
    ],
    'held': <Map<String, dynamic>>[for (final HeldSms h in held) h.toJson()],
    'written': written,
    'collapsed': collapsed,
    if (armedAt != null) 'armed': armedAt!.toIso8601String(),
    if (refs.isNotEmpty) 'refs': refs,
    if (refOf.isNotEmpty) 'refOf': refOf,
    if (review.isNotEmpty) 'review': review.toList(),
    if (dismissed.isNotEmpty) 'dismissed': dismissed.toList(),
  };

  void load(Map<String, dynamic> j) {
    sources.clear();
    held.clear();
    written.clear();
    collapsed.clear();
    armedAt = DateTime.tryParse('${j['armed'] ?? ''}');
    refs.clear();
    refOf.clear();
    review.clear();
    dismissed.clear();
    final dynamic dsm = j['dismissed'];
    if (dsm is List) {
      dismissed.addAll(<String>[for (final dynamic k in dsm) '$k']);
    }
    final dynamic rv = j['review'];
    if (rv is List) {
      review.addAll(<String>[for (final dynamic id in rv) '$id']);
    }
    final dynamic ro = j['refOf'];
    if (ro is Map) {
      for (final MapEntry<dynamic, dynamic> e in ro.entries) {
        final String id = '${e.key}'.trim();
        if (id.isNotEmpty) refOf[id] = '${e.value}';
      }
    }
    final dynamic rf = j['refs'];
    if (rf is Map) {
      for (final MapEntry<dynamic, dynamic> e in rf.entries) {
        final String id = '${e.value}'.trim();
        if (id.isNotEmpty) refs['${e.key}'] = id;
      }
    }
    final dynamic s = j['sources'];
    if (s is List) {
      for (final dynamic row in s) {
        if (row is Map<String, dynamic>) sources.add(SmsSource.fromJson(row));
      }
    }
    final dynamic h = j['held'];
    if (h is List) {
      for (final dynamic row in h) {
        if (row is Map<String, dynamic>) held.add(HeldSms.fromJson(row));
      }
    }
    final dynamic w = j['written'];
    if (w is Map) {
      for (final MapEntry<dynamic, dynamic> e in w.entries) {
        // An id written by an older build is a number; it is kept as the text
        // of that number, so it still matches the entry it named while those
        // rows are on the device. Nothing is dropped here, and nothing is
        // invented: an id that no longer names a row is dealt with where the
        // rows are replaced, not here.
        final String id = '${e.value}'.trim();
        if (id.isNotEmpty) written['${e.key}'] = id;
      }
    }
    final dynamic c = j['collapsed'];
    if (c is Map) {
      for (final MapEntry<dynamic, dynamic> e in c.entries) {
        collapsed['${e.key}'] = int.tryParse('${e.value}') ?? 1;
      }
    }
  }
}

/// What one pass over the phone's messages did.
/// One old message the import understood, waiting for him to tick it.
class ImportCandidate {
  ImportCandidate({
    required this.message,
    required this.amount,
    required this.outgoing,
    required this.when,
    required this.date,
    required this.accountId,
    required this.merchant,
    required this.bankName,
    required this.dedupeKey,
    required this.dup,
    required this.noAccount,
    this.transfer = false,
  });

  final SmsMessage message;
  final double amount;
  final bool outgoing;

  /// The reader read this message as a movement between accounts rather than a
  /// purchase. It is carried here because the write has to know it too: an
  /// import that wrote every outgoing message as an expense turned an IPN
  /// transfer into money he had spent.
  final bool transfer;
  final DateTime when;
  final String date;
  final String accountId;
  final String merchant;
  final String bankName;
  final String dedupeKey;

  /// Already in the ledger, so it is shown dimmed and cannot be ticked.
  final bool dup;

  /// No account to put it in: shown with that reason, not tickable.
  final bool noAccount;
}

class SmsIngestReport {
  const SmsIngestReport({
    this.written = 0,
    this.collapsed = 0,
    this.held = 0,
    this.dismissed = 0,
    this.newAccounts = const <String>[],
    this.renamed = const <String>[],
  });

  /// Messages that became entries.
  final int written;

  /// Messages that carried a transaction already in the ledger.
  final int collapsed;

  /// Messages that could not be read and now wait to be taught.
  final int held;

  /// Messages he cleared off the review list, seen again and left alone.
  final int dismissed;

  /// Accounts made because a sender was new, by the name read from the message.
  final List<String> newAccounts;

  /// Accounts whose name a later message improved before he corrected it.
  final List<String> renamed;

  int get total => written + collapsed + held + dismissed;
}
