/// Choosing the account an entry, a bill or a payment is filed against.
///
/// One sheet, because there were two ways to pick the same thing: the entry
/// page opened this list with each account's bank mark and its currency, and
/// the bill sheet drew a row of name-only chips. Two shapes for one question
/// read as two different apps. The chips are gone; every screen that asks
/// "which account" asks it here.
library;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'accounts_screen.dart';

/// Opens the list and answers with the account he picked, or null.
///
/// [accounts] is what the caller is allowed to offer - a transfer offers only
/// the other end's currency, a bill offers every account it can be paid from -
/// and [emptyNote] is the sentence shown when there is nothing to offer.
Future<String?> showAccountPickerSheet(
  BuildContext context, {
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required List<Account> accounts,
  required String current,
  String emptyNote = '',
  bool allowAdd = true,
}) {
  return showModalBottomSheet<String>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext c) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            16,
            Space.page,
            16 + bottomInset(context),
          ),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                t.pickAccount,
                style: MoneyText.base(
                  p,
                  size: 16,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 10),
              // A transfer needs a second account. With only one, this sheet
              // used to open empty - a blank panel with its title pinned at the
              // bottom edge - so a man with one account who tried a transfer
              // reached a dead end with nothing telling him why.
              if (accounts.isEmpty) ...<Widget>[
                Text(
                  emptyNote,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    color: p.ink2,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                if (allowAdd)
                  GestureDetector(
                    onTap: () {
                      Navigator.of(c).pop();
                      showAccountSheet(
                        context,
                        store: store,
                        account: null,
                      );
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        t.addAccount,
                        style: MoneyText.base(
                          p,
                          size: 13.5,
                          w: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
              ],
              for (final Account a in accounts)
                GestureDetector(
                  onTap: () => Navigator.of(c).pop(a.id),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 56,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.ring),
                    ),
                    child: Row(
                      children: <Widget>[
                        accountMark(p, a),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MoneyText.base(
                              p,
                              size: 13.5,
                              w: FontWeight.w600,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            currencyLabel(
                              store.data.currencyOfAccount(a.id),
                              ar,
                            ),
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              color: p.ink3,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // One account per entry, so one tick: only the account
                        // this picker is choosing carries the mark.
                        if (a.id == current)
                          Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: p.accentText,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
}

/// An account's bank mark: the picture he chose, or the plain tile when he has
/// not chosen one.
Widget accountMark(Palette p, Account? a) {
  if (a != null && a.icon.isNotEmpty) {
    return Container(
      width: 34,
      height: 34,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Image.asset(a.icon, width: 26, height: 26, fit: BoxFit.contain),
    );
  }
  return Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: p.ring),
    ),
    child: Text(
      (a?.name.isNotEmpty ?? false)
          ? a!.name.characters.first.toUpperCase()
          : '•',
      style: MoneyText.base(
        p,
        size: 14,
        w: FontWeight.w700,
        color: p.ink2,
        height: 1.1,
        tracking: 0,
      ),
    ),
  );
}

/// The account field: the chosen account with its bank mark and its currency,
/// opening the list above.
///
/// The entry page, the bill sheet and the pay sheet all draw this one widget,
/// so "which account" is the same control wherever it is asked - and an account
/// that has no picture is still recognisable, because the mark falls back to
/// its first letter.
class AccountField extends StatelessWidget {
  const AccountField({
    super.key,
    required this.p,
    required this.label,
    required this.name,
    required this.currency,
    required this.mark,
    required this.onTap,
  });

  final Palette p;
  final String label;

  /// The chosen account's name, or the prompt when nothing is chosen yet.
  final String name;

  /// The chosen account's currency, empty when nothing is chosen.
  final String currency;

  final Account? mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        // Part of a text field's tap region: with a keyboard up, a tap here
        // belongs to this control, not to the tap that dismisses the keyboard.
        TextFieldTapRegion(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                children: <Widget>[
                  accountMark(p, mark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                  if (currency.isNotEmpty)
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        currency,
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          color: p.ink3,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  Icon(Icons.expand_more_rounded, size: 18, color: p.ink3),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
