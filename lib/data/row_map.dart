/// The app's models as rows, and rows as the app's models.
///
/// One place, so a column name is spelled once. The rules the database states
/// are applied here rather than at every call site:
///
/// * `user_id`, `rev`, `created_at` and `updated_at` are the database's. They
///   are never sent, and a row read back carries them without the model keeping
///   them.
/// * An empty string is stored as null on a nullable column, so "no account" and
///   "no account chosen" are one thing rather than two.
/// * Money is a number in the account's own currency, and the reading side goes
///   through [coerce] because PostgREST returns a numeric as a number or as a
///   string.
/// * A bill's paid months are not a column. They are rows in `bill_periods`,
///   one per month, because that is what can be un-paid one month at a time.
library;

import 'picture_store.dart';
import 'coerce.dart' as coerce;
import 'ids.dart';
import 'ledger.dart';
import 'installment.dart';
import 'models.dart';

/// A value that belongs in a nullable column: empty means absent.
Object? _orNull(String v) => v.trim().isEmpty ? null : v.trim();

/// A value that names another row: the uuid the server knows it by, or nothing.
/// A legacy id is mapped, never sent as it stands - one `a1` in a `uuid` column
/// refuses the whole row with `invalid input syntax for type uuid`.
String? _uuidOr(String v) => v.trim().isEmpty ? null : uuidOf(v);

/// A value that belongs in a column the table requires. Empty is written as an
/// empty string, never as null: one null refuses the whole row with 23502, and
/// that refusal is how a row looked saved and was never there.
String _required(String v) => v.trim();

/// The `source` column's own vocabulary.
///
/// The table holds `check (source in ('','sms'))`, and nothing else. The app
/// keeps more in its own copy - which sender, which message, whether the row
/// came from the fee rule - because the screens use it: the review list and the
/// fee's own guard. Sending that detail is what made every row the automation
/// wrote refused with 23514 "entries_source_known", on every build, while a
/// typed row went through: a typed row's source is empty.
String sourceColumn(String v) => v.trim().isEmpty ? '' : 'sms';

/// The date and the time an entry happened.
String entryPeriodOf(Row row) {
  final String day = coerce.day(row['occurred_on']) ?? '';
  return day.length >= 7 ? day.substring(0, 7) : '';
}

// ------------------------------------------------------------------ entries --

/// An entry as the `entries` table holds it.
Row entryRow(Entry e) => <String, dynamic>{
  'id': uuidOf(e.id),
  'occurred_on': e.date,
  'occurred_at': coerce.clock(e.time),
  'kind': e.type,
  'amount': e.amount,
  // Required by the table: a movement always names an account, so this is never
  // sent as null.
  'account_id': _uuidOr(e.accountId),
  'to_account_id': e.type == 'xfer' ? _uuidOr(e.toAccountId) : null,
  'category_id': _uuidOr(e.categoryId),
  'merchant': e.merchant,
  'description': e.description,
  'tags': e.tags,
  'bill_id': _uuidOr(e.billId),
  // Required by the table, with '' as its default. Sent as null, one movement
  // refused the whole row with 23502 and nothing reached the account; every
  // row already there holds '', so an empty source is written as '' rather
  // than given a second spelling. Only the two values the check allows travel;
  // the app's own detail stays on the phone.
  'source': sourceColumn(e.source),
  // Left out entirely when there is no picture, not written as null: the
  // column arrives with a migration, and a build that names a column the
  // database does not have yet cannot save a single entry. An entry with no
  // picture therefore saves on both sides of that migration.
  //
  // Only a path on the account is written. A picture picked a moment ago is a
  // key on this phone and nothing else: sending it would put a name on the
  // account that no file answers to, and waiting for the upload before the row
  // went up is what kept an entry on the phone while a picture crawled. The
  // row goes first without it, and the picture is patched in when it lands.
  if (isAccountPath(e.pic)) 'photo_key': e.pic,
};

/// An entry read from the `entries` table.
///
/// A row that names no account or no category is not a row this app wrote: the
/// table refuses both. It is read as it stands rather than guessed at, so a
/// broken row shows under Uncategorized instead of disappearing.
Entry entryFromRow(Row r) => Entry(
  id: coerce.text(r['id']),
  date: coerce.day(r['occurred_on']) ?? '',
  amount: coerce.money(r['amount']),
  type: coerce.text(r['kind']).isEmpty ? 'out' : coerce.text(r['kind']),
  categoryId: coerce.text(r['category_id']),
  accountId: coerce.text(r['account_id']),
  toAccountId: coerce.text(r['to_account_id']),
  merchant: coerce.text(r['merchant']),
  description: coerce.text(r['description']),
  month: entryPeriodOf(r),
  time: coerce.clock(r['occurred_at']) ?? '',
  tags: coerce.tags(r['tags']),
  billId: coerce.text(r['bill_id']),
  source: coerce.text(r['source']),
  pic: coerce.text(r['photo_key']),
);

// ----------------------------------------------------------------- accounts --

Row accountRow(Account a) => <String, dynamic>{
  'id': uuidOf(a.id),
  'name': a.name,
  'kind': a.kind,
  'opening': a.opening,
  // Required by the table, so it is never null: an account with no currency of
  // its own is written as an empty string and read back as the display
  // currency, exactly as before.
  'currency': _required(a.currency),
  'credit_limit': a.limit,
  'grace_days': a.graceDays,
  'icon': a.icon,
  // A device key is not a path the account can read; see the note on the
  // entry's `photo_key`.
  'picture_path': isAccountPath(a.pic) ? a.pic : null,
  'match_keys': a.keys,
  // The InstaPay fee switch. It was in the model and in the phone's own
  // document, and missing from this row: the editor saved it, the row dropped
  // it, and the next launch read the account back without it.
  'add_instapay_fee': a.addInstapayFee,
};

Account accountFromRow(Row r) => Account(
  id: coerce.text(r['id']),
  name: coerce.text(r['name']),
  opening: coerce.money(r['opening']),
  kind: coerce.text(r['kind']).isEmpty ? 'cash' : coerce.text(r['kind']),
  icon: coerce.text(r['icon']),
  currency: coerce.text(r['currency']),
  limit: coerce.money(r['credit_limit']),
  graceDays: (r['grace_days'] is num)
      ? (r['grace_days'] as num).toInt()
      : int.tryParse('${r['grace_days'] ?? ''}') ?? 0,
  keys: coerce.tags(r['match_keys']),
  pic: coerce.text(r['picture_path']),
  addInstapayFee: r['add_instapay_fee'] == true,
);

// --------------------------------------------------------------- categories --

Row categoryRow(Category c, {int sortOrder = 0, String legacyId = ''}) =>
    <String, dynamic>{
      'id': uuidOf(c.id),
      'parent_id': _uuidOr(c.group),
      'name_en': c.en,
      'name_ar': c.ar,
      'icon': c.icon,
      'emoji': c.emoji,
      'picture_path': isAccountPath(c.pic) ? c.pic : null,
      'sort_order': sortOrder,
      if (legacyId.isNotEmpty) 'legacy_id': legacyId,
    };

Category categoryFromRow(Row r) => Category(
  id: coerce.text(r['id']),
  en: coerce.text(r['name_en']),
  ar: coerce.text(r['name_ar']),
  group: coerce.text(r['parent_id']),
  icon: coerce.text(r['icon']),
  emoji: coerce.text(r['emoji']),
  pic: coerce.text(r['picture_path']),
);

// -------------------------------------------------------------------- bills --

/// A bill as the `bills` table holds it. Its paid months are not here: they are
/// rows in `bill_periods`, one per month.
Row billRow(Bill b) => <String, dynamic>{
  'id': uuidOf(b.id),
  'name': b.name,
  'amount': b.amount,
  'is_subscription': b.sub,
  'due_day': b.day,
  'account_id': _uuidOr(b.accountId),
  'category_id': _uuidOr(b.categoryId),
  'starts_period': _orNull(b.startMonth),
  'ends_period': _orNull(b.endMonth),
  'paused': b.paused,
};

Bill billFromRow(Row r, {List<String> paidMonths = const <String>[]}) => Bill(
  id: coerce.text(r['id']),
  name: coerce.text(r['name']),
  amount: coerce.money(r['amount']),
  sub: coerce.flag(r['is_subscription']),
  day: (r['due_day'] is num)
      ? (r['due_day'] as num).toInt()
      : int.tryParse('${r['due_day'] ?? ''}') ?? 1,
  accountId: coerce.text(r['account_id']),
  categoryId: coerce.text(r['category_id']),
  startMonth: coerce.text(r['starts_period']),
  endMonth: coerce.text(r['ends_period']),
  paused: coerce.flag(r['paused']),
  paidMonths: paidMonths,
);

// ------------------------------------------------------------- installments --

/// A plan as the `installments` table holds it. Its payments are rows in
/// `installment_payments`, one per period; the total, the count and the first
/// period are the only things he typed.
Row installmentRow(Installment plan) => <String, dynamic>{
  'id': uuidOf(plan.id),
  'name': plan.name,
  'total': plan.total,
  'payments': plan.count,
  'first_period': plan.firstMonth,
  'due_day': plan.dueDay,
  'account_id': _uuidOr(plan.accountId),
  'category_id': _uuidOr(plan.categoryId),
  'paused': plan.paused,
};

Installment installmentFromRow(Row r, {List<String> paidMonths = const <String>[]}) =>
    Installment(
      id: coerce.text(r['id']),
      name: coerce.text(r['name']),
      total: coerce.money(r['total']),
      count: (r['payments'] is num)
          ? (r['payments'] as num).toInt()
          : int.tryParse('${r['payments'] ?? ''}') ?? 2,
      firstMonth: coerce.text(r['first_period']),
      dueDay: (r['due_day'] is num)
          ? (r['due_day'] as num).toInt()
          : int.tryParse('${r['due_day'] ?? ''}') ?? 1,
      accountId: coerce.text(r['account_id']),
      categoryId: coerce.text(r['category_id']),
      paused: coerce.flag(r['paused']),
      paidMonths: paidMonths,
    );

/// One payment of one plan: which period it settles, what it costs, when it is
/// due, and the transaction that paid it when there is one.
Row installmentPaymentRow({
  required String planId,
  required InstallmentPayment payment,
  required String dueOn,
  String entryId = '',
  bool paid = false,
  String paidAt = '',
}) => <String, dynamic>{
  'installment_id': uuidOf(planId),
  'period': payment.month,
  'number': payment.number,
  'amount': payment.amount,
  'due_on': dueOn,
  'entry_id': _uuidOr(entryId),
  'paid_at': paidAt.isEmpty ? null : paidAt,
};

/// Which period a payment row names, as `yyyy-MM`, or empty when it is not one.
String paymentPeriodOf(Row r) {
  final String p = coerce.text(r['period']);
  return RegExp(r'^\d{4}-\d{2}$').hasMatch(p) ? p : '';
}

/// Whether the row says the payment was made.
bool paymentPaid(Row r) => r['paid_at'] != null && coerce.text(r['paid_at']).isNotEmpty;

// ------------------------------------------------------------- bill periods --

/// One month of one bill: paid or skipped, and which transaction paid it.
Row periodRow(
  String billId,
  String period, {
  String status = 'paid',
  String entryId = '',
}) => <String, dynamic>{
  'bill_id': uuidOf(billId),
  'period': period,
  'status': status,
  'entry_id': _uuidOr(entryId),
};

/// The month a period row names, as `yyyy-MM`, or empty when it is not one.
String periodMonthOf(Row r) {
  final String p = coerce.text(r['period']);
  return RegExp(r'^\d{4}-\d{2}$').hasMatch(p) ? p : '';
}

/// True when the row is a paid month and not a tombstone or a skip.
bool periodIsPaid(Row r) => coerce.text(r['status']) == 'paid';

// -------------------------------------------------------------------- goals --

Row goalRow(Goal g) => <String, dynamic>{
  'id': uuidOf(g.id),
  'name': g.name,
  'saved': g.saved,
  'target': g.target,
};

Goal goalFromRow(Row r) => Goal(
  id: coerce.text(r['id']),
  name: coerce.text(r['name']),
  saved: coerce.money(r['saved']),
  target: coerce.money(r['target']),
);

// ------------------------------------------------------------------ budgets --

/// A budget is a pair: the category and the limit. There is no id.
Row budgetRow(String categoryId, double amount) => <String, dynamic>{
  'category_id': uuidOf(categoryId),
  'amount': amount,
};

// ----------------------------------------------------------------- profiles --

/// Which column of the account's profile row each setting lives in.
///
/// One table of the mapping, so a change made on a screen writes the column it
/// belongs to and never a column he did not touch.
const Map<String, String> kProfileColumnOf = <String, String>{
  'name': 'display_name',
  'nameEn': 'name_en',
  'avatar': 'avatar_path',
  'lang': 'lang',
  'country': 'country',
  'cur': 'currency',
  'theme': 'theme',
  'accent': 'accent',
  'monthStart': 'month_start',
  'automation': 'automation_config',
};

/// Settings as the one `profiles` row holds them.
///
/// The name and avatar come from the device's own record, which is where
/// they live until this row carries them. `email_verified` is the account's to
/// state: it is written here when the server says so, and never sent by a save.
Row profileRow(
  Settings s, {
  String name = '',
  String avatar = '',
  bool? currencyChosen,
}) => <String, dynamic>{
  'lang': s.lang,
  'country': s.country,
  'currency': s.currency,
  if (currencyChosen != null) 'currency_chosen': currencyChosen,
  'theme': s.theme,
  'accent': s.accent,
  'month_start': s.monthStart,
  'display_name': name,
  'name_en': _orNull(s.nameEn),
  'avatar_path': _orNull(avatar),
};

/// The settings a `profiles` row carries.
///
/// A column that is absent keeps the value the device already holds, so a pull
/// of a row written before a column existed cannot blank a setting.
Settings settingsFromProfile(Row r, {Settings? fallback}) {
  final Settings f = fallback ?? Settings();
  String pick(String key, String was) {
    if (!r.containsKey(key)) return was;
    final String v = coerce.text(r[key]);
    return v.isEmpty && was.isNotEmpty ? was : v;
  }

  final Object? start = r['month_start'];
  final int monthStart = start is num
      ? start.toInt().clamp(1, 28)
      : (int.tryParse('${start ?? ''}') ?? f.monthStart).clamp(1, 28);
  return Settings(
    lang: pick('lang', f.lang),
    country: pick('country', f.country),
    currency: pick('currency', f.currency),
    theme: pick('theme', f.theme),
    accent: pick('accent', f.accent),
    name: pick('display_name', f.name),
    nameEn: pick('name_en', f.nameEn),
    email: pick('email', f.email),
    emailVerified: r.containsKey('email_verified')
        ? coerce.flag(r['email_verified'])
        : f.emailVerified,
    monthStart: monthStart,
    avatar: pick('avatar_path', f.avatar),
  );
}

/// Whether this device's currency is his choice or still the country's default.
bool currencyChosenOf(Row r) => coerce.flag(r['currency_chosen']);
