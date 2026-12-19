/// A new account is not a failure, and the four quick actions have to be
/// readable in the light theme.
///
/// The tester's walk: 12,000 opening, one 150 expense, no income recorded and
/// no budget, and Home's first sentence under the balance was "Over by 150 EGP
/// with no income recorded this month". And in light mode Income, Budget and
/// Transfer read at 2.9, 2.5 and 4.0 to 1 against their own wash, under the
/// 4.5 floor.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';
import 'package:moneyday/screens/home_screen_b.dart';

MoneyData _fresh({
  double income = 0,
  Map<String, double> budgets = const <String, double>{},
}) {
  final DateTime now = DateTime.now();
  final String month = periodKeyOf(now, 25);
  return MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(
        id: 'cib',
        name: 'CIB',
        kind: 'bank',
        currency: 'EGP',
        opening: 12000,
      ),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'home', en: 'Home', ar: 'البيت'),
    ],
    budgets: budgets,
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: '1',
        date: '${now.year}-${now.month.toString().padLeft(2, '0')}-01',
        type: 'out',
        amount: 150,
        categoryId: 'food',
        accountId: 'cib',
      ),
      if (income > 0)
        Entry(
          id: '2',
          date: '${now.year}-${now.month.toString().padLeft(2, '0')}-02',
          type: 'in',
          amount: income,
          accountId: 'cib',
        ),
    ],
    month: month,
  );
}

/// WCAG relative luminance and contrast, the numbers the tester quotes.
double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _ratio(Color a, Color b) {
  final double la = _lum(a), lb = _lum(b);
  final double hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

Color _wash(Color c, Color surface) =>
    Color.alphaBlend(c.withValues(alpha: 0.10), surface);

void main() {
  group('the over/under line', () {
    test('says nothing on a fresh account with one expense and no income', () {
      final MoneyData d = _fresh();
      expect(d.spent, 150);
      expect(d.income, 0);
      expect(d.budgetTotal, 0);
      expect(
        d.overrunSpeaks,
        isFalse,
        reason: 'nothing is over anything on his first day',
      );
    });

    test('speaks once there is income to be over', () {
      final MoneyData d = _fresh(income: 100);
      expect(d.overrunSpeaks, isTrue);
    });

    test('speaks once there is a budget to be over', () {
      final MoneyData d = _fresh(budgets: <String, double>{'food': 100});
      expect(d.overrunSpeaks, isTrue);
    });

    test('stays quiet while spending is inside the income', () {
      final MoneyData d = _fresh(income: 5000);
      expect(d.overrunSpeaks, isFalse);
    });
  });

  group('the quick actions in the light theme', () {
    const Color surface = Color(0xFFFFFFFF);
    for (final MapEntry<String, Color> e in <String, Color>{
      'Income': kActionIncomeLight,
      'Transfer': kActionTransferLight,
      'Budget': kActionBudgetLight,
    }.entries) {
      test('${e.key} reads at 4.5 to 1 or better on its own wash', () {
        final double r = _ratio(e.value, _wash(e.value, surface));
        expect(
          r,
          greaterThanOrEqualTo(4.5),
          reason: 'measured ${r.toStringAsFixed(2)}:1',
        );
      });
    }
  });
}
