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
  ].join(' ').toLowerCase();
}
