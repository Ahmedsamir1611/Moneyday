/// No account goes below zero.
///
/// His rule, in his words: cash, a bank account and a mobile wallet refuse a
/// movement that would take them under zero, and a card refuses when the
/// available credit reaches zero, because a card's balance is a debt.
///
/// This is the app's copy of the rule, so it can refuse before writing and say
/// why in his sentence with the real numbers. The database holds the same rule
/// as the thing that decides: the app is not the only writer.
///
/// A movement is judged as of its own date, which is what the ledger means: a
/// charge that was fine on the 3rd stays fine when he logs it late.
library;

import '../i18n/strings.dart';
import 'format.dart';
import 'models.dart';

/// Why a movement was refused, with everything the sentence needs.
class BalanceRefusal {
  const BalanceRefusal({
    required this.account,
    required this.available,
    required this.currency,
    required this.card,
    required this.needsLimit,
    required this.needsOpening,
    required this.on,
  });

  final Account account;

  /// What the account holds now, or the credit it has left when it is a card.
  /// Never negative: a refusal says how much is actually there.
  final double available;
  final String currency;
  final bool card;

  /// A card with no limit set. The sentence asks for the limit rather than
  /// claiming there is no credit, because a card made before limits existed
  /// would otherwise refuse every movement on the day this ships.
  final bool needsLimit;

  /// An account with nothing in it. The sentence points him at setting the
  /// balance first, which is what he said he does.
  final bool needsOpening;

  /// The date the movement was judged on.
  final String on;
}

/// The sentence for a refusal, in his words, with the real numbers.
String refusalSentence(BalanceRefusal r, MoneyStrings t, bool ar) {
  final String amount = formatMoney(r.available);
  final String currency = currencyLabel(r.currency, ar);
  if (r.needsLimit) return t.setCardLimit(r.account.name);
  if (r.card) return t.noCreditLeft(r.account.name, amount, currency);
  if (r.needsOpening) return t.setBalanceFirst(r.account.name);
  return t.noBalance(r.account.name, amount, currency);
}

/// An account that a bank message has taken under the floor: what it is short
/// by, so the app can name the gap and offer to fix the opening balance.
class AccountShort {
  const AccountShort({
    required this.accountId,
    required this.name,
    required this.currency,
    required this.shortBy,
  });

  final String accountId;
  final String name;
  final String currency;
  final double shortBy;
}

/// The refusal for a movement, or null when it fits.
///
/// [skipId] is the entry being edited: its own old value must not be counted,
/// or changing 100 to 90 would be refused for the 100 that is no longer there.
/// Money compared the way it is written, not the way it is stored.
///
/// A balance is a running sum of doubles, and a sum can land a hair under the
/// figure it should be: 10.10 and 0.20 come to 10.299999999999999. Compared raw,
/// a 10.30 movement against that balance was refused as "no balance" by a
/// sentence that printed the balance as 10.30, which is the app refusing money
/// it had just told him he had. Both sides go to whole piasters first, because a
/// piaster is the smallest amount either of them can be.
int _cents(double v) => (v * 100).round();

BalanceRefusal? refusalFor(
  MoneyData d, {
  required String accountId,
  required double amount,
  required String kind,
  required String date,
  String skipId = '',
}) {
  // Money coming in never takes an account under.
  if (kind == 'in') return null;
  if (amount <= 0) return null;
  Account? a;
  for (final Account each in d.accounts) {
    if (each.id == accountId) {
      a = each;
      break;
    }
  }
  if (a == null) return null;

  final double signed = balanceAsOf(d, a, date, skipId: skipId);
  final String currency = d.currencyOfAccount(a.id);

  if (a.kind == 'card') {
    // A card's signed balance is negative when he owes: what is left to spend is
    // the limit less the debt.
    final double left = a.limit + signed;
    if (a.limit <= 0) {
      return BalanceRefusal(
        account: a,
        available: 0,
        currency: currency,
        card: true,
        needsLimit: true,
        needsOpening: false,
        on: date,
      );
    }
    if (_cents(amount) > _cents(left)) {
      return BalanceRefusal(
        account: a,
        available: left < 0 ? 0 : left,
        currency: currency,
        card: true,
        needsLimit: false,
        needsOpening: false,
        on: date,
      );
    }
    return null;
  }

  if (_cents(amount) > _cents(signed)) {
    return BalanceRefusal(
      account: a,
      available: signed < 0 ? 0 : signed,
      currency: currency,
      card: false,
      needsLimit: false,
      needsOpening: signed <= 0,
      on: date,
    );
  }
  return null;
}

/// What an account holds as of a date, in the account's own currency.
///
/// The same arithmetic the screens use, with one difference that matters here:
/// the other leg of a transfer between two currencies is not added, because
/// nothing is ever converted. A transfer that leaves a wallet in dollars cannot
/// silently fund a balance in pounds.
double balanceAsOf(MoneyData d, Account a, String on, {String skipId = ''}) {
  double v = a.opening;
  final String mine = d.currencyOfAccount(a.id);
  for (final Entry e in d.entries) {
    if (skipId.isNotEmpty && e.id == skipId) continue;
    if (e.date.compareTo(on) > 0) continue;
    if (e.accountId == a.id) {
      v += e.type == 'in' ? e.amount : -e.amount;
    } else if (e.isTransfer && e.toAccountId == a.id) {
      if (d.currencyOfAccount(e.accountId) == mine) v += e.amount;
    }
  }
  return v;
}
