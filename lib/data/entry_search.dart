/// What an activity row is called, and what it can be found by.
///
/// Both live here, next to each other, because they have to agree: the search
/// box matched category names, the note and the merchant, but not the words the
/// row actually prints. A transfer is called "Transfer" and a card repayment
/// "Card repayment"; neither is a category name, so neither could be found
/// while both were on screen. The row title is now the first thing the search
/// reads, in both languages, and the row itself is drawn with this same
/// function, so the two cannot drift apart again.
library;

import '../i18n/strings.dart';
import 'format.dart';
import 'models.dart';

/// What a row is called. A repayment onto a card has no merchant and no
/// category, so it is named for what it is, in the title position where a
/// merchant name sits on every other row.
String entryRowTitle(MoneyData d, Entry e, MoneyStrings t) {
  if (e.isTransfer) {
    final Account? to = d.accountOf(e.toAccountId);
    if (to != null && to.kind == 'card') return t.cardRepayment;
    // A transfer is named for what it is. It has no category of its own, and a
    // category left on the row from elsewhere is not what it is either.
    return t.transfer;
  }
  // The category names the row, the way he reads his own list: "Groceries",
  // then "Carrefour · CIB · 19:40" underneath. The merchant is a detail, not
  // the title, and a row with no merchant still has its category to be called
  // by.
  final Category? cat = d.categoryOf(e.categoryId);
  if (cat != null && cat.name(t.ar).isNotEmpty) return cat.name(t.ar);
  if (e.merchant.isNotEmpty) return e.merchant;
  if (e.description.isNotEmpty) return e.description;
  if (e.isIncome) return t.income;
  return t.expense;
}

/// The account line under a row: which account the money moved in or out of,
/// and, on a transfer, both ends of it.
///
/// One end is not the story. "CIB" under a transfer says where the money came
/// from and leaves him guessing where it went, and the destination is on the
/// entry already (`toAccountId`), so nothing has to be looked up to print it.
/// When the two accounts hold different currencies the destination's currency
/// is named too, because the figure on the row is the source account's and a
/// bare number would be read as the wrong money.
String entryAccountLine(MoneyData d, Entry e, MoneyStrings t) {
  // The account's NAME, never its kind: his accounts are called "CIB" and
  // "Wallet", and both are of the kind cash. Printing the kind would read
  // "CIB -> Cash" where he expects "CIB -> Wallet", which looks deliberate and
  // is wrong.
  final String from = d.accountOf(e.accountId)?.name ?? '';
  if (!e.isTransfer) return from;
  final Account? to = d.accountOf(e.toAccountId);
  if (to == null || to.name.isEmpty) return from;
  final String fromCur = d.currencyOfAccount(e.accountId);
  final String toCur = d.currencyOfAccount(e.toAccountId);
  final String toName = toCur == fromCur
      ? to.name
      : '${to.name} (${currencyLabel(toCur, t.ar)})';
  if (from.isEmpty) return toName;
  return _directional('$from', toName);
}

/// Two names and an arrow between them, laid out in the direction the names are
/// written rather than the direction of the screen.
///
/// The arrow has to point the way the line is read, and which way that is
/// depends on the names, not on the language of the app: "CIB" and "Wallet" are
/// Latin, so inside an Arabic screen they are still read left to right, and a
/// left-pointing arrow would point back at where the money came from. Two
/// Arabic names are read right to left, and there the arrow mirrors.
///
/// The whole line is wrapped in a first-strong isolate (U+2068 ... U+2069), so
/// the two names and the arrow are laid out as one unit inside whatever
/// paragraph they land in, instead of being reordered against each other.
String _directional(String from, String to) {
  final bool rtl = _startsRtl(from) || _startsRtl(to);
  final String arrow = rtl ? '\u2190' : '\u2192';
  return '\u2068$from $arrow $to\u2069';
}

/// True when the first letter of [text] is one that reads right to left.
bool _startsRtl(String text) {
  for (final int rune in text.runes) {
    final bool arabic =
        (rune >= 0x0600 && rune <= 0x06FF) || // Arabic
        (rune >= 0x0750 && rune <= 0x077F) || // Arabic supplement
        (rune >= 0x0590 && rune <= 0x05FF) || // Hebrew
        (rune >= 0xFB50 && rune <= 0xFDFF) || // Arabic presentation A
        (rune >= 0xFE70 && rune <= 0xFEFF); // Arabic presentation B
    if (arabic) return true;
    final bool latin =
        (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);
    if (latin) return false;
  }
  return false;
}

/// Everything a row answers to: the words printed on it in both languages,
/// then the category's own two names, the merchant, the note, the month, the
/// time, its tags and its account.
///
/// The printed title comes first because that is what he is reading when he
/// types. A row titled by its merchant, or by "Transfer", is found by those
/// words; a row titled by a category is found by that category in either
/// language, whichever one the screen happens to be in.
String entrySearchText(
  MoneyData d,
  Entry e, {
  String accountName = '',
}) {
  final Category? cat = d.categoryOf(e.categoryId);
  // Its parent too: he types "transp" for the Transport group and expects the
  // taxi rows under it, which is how he reads his own spending.
  final Category? main = d.mainOf(cat);
  return <String>[
    entryRowTitle(d, e, const MoneyStrings('ar')),
    entryRowTitle(d, e, const MoneyStrings('en')),
    cat?.name(true) ?? '',
    cat?.name(false) ?? '',
    main?.name(true) ?? '',
    main?.name(false) ?? '',
    e.merchant,
    e.description,
    e.month,
    e.time,
    e.tags.join(' '),
    accountName,
    // Both ends of a transfer, so the destination he can see is the
    // destination he can type.
    if (e.isTransfer) d.accountOf(e.toAccountId)?.name ?? '',
  ].join(' ').toLowerCase();
}
