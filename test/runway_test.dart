/// The forecast on the Insights card.
///
/// One question: at the rate he is actually spending, does the money in this
/// cycle reach the end of it? Every case below is about the number being
/// honest - no rate from two days, no rate that counts a transfer as spending,
/// and no card at all when there is nothing to say.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/period.dart';

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A cycle that started 20 days ago and has [left] days to run.
MoneyData _data({
  required double budget,
  required List<Entry> entries,
  int left = 5,
  List<Bill> bills = const <Bill>[],
}) {
  final DateTime now = DateTime.now();
  final int start = 1;
  final DateTime cycleStart = DateTime(now.year, now.month, now.day - 19);
  return MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: start),
    accounts: <Account>[
      Account(id: 'a1', name: 'Cash', kind: 'cash', opening: 1000),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'fees', en: 'Bank fees', ar: 'مصاريف بنك'),
      Category(id: 'xfer', en: 'Transfer', ar: 'تحويل'),
    ],
    budgets: <String, double>{'food': budget},
    goals: <Goal>[],
    bills: bills,
    entries: entries,
    month: periodKeyOf(cycleStart, start),
  );
}

Entry _row(
  int daysAgo,
  double amount, {
  String type = 'out',
  String cat = 'food',
  String merchant = 'SHOP',
  String to = '',
}) {
  final DateTime d = DateTime.now().subtract(Duration(days: daysAgo));
  return Entry(
    id: 'e$daysAgo-$amount-$type',
    date: _ymd(d),
    amount: amount,
    type: type,
    categoryId: cat,
    accountId: 'a1',
    toAccountId: to,
    merchant: merchant,
    month: periodKeyOf(d, 1),
  );
}

void main() {
  test('fewer than three days of spending is no forecast at all', () {
    final MoneyData d = _data(
      budget: 500,
      entries: <Entry>[_row(1, 50), _row(2, 60)],
    );
    expect(d.runway, isNull);
  });

  test('no spending is no forecast', () {
    final MoneyData d = _data(budget: 500, entries: <Entry>[]);
    expect(d.runway, isNull);
  });

  test('no budget is no forecast', () {
    final MoneyData d = _data(
      budget: 0,
      entries: <Entry>[_row(1, 50), _row(2, 50), _row(3, 50)],
    );
    expect(d.runway, isNull);
  });

  test('a transfer and a bank fee are not spending', () {
    final MoneyData d = _data(
      budget: 500,
      entries: <Entry>[
        _row(1, 50),
        _row(2, 50),
        _row(3, 50),
        _row(4, 300, type: 'xfer', cat: 'xfer', merchant: 'QNB'),
        _row(4, 0.5, cat: 'fees', merchant: 'InstaPay fee'),
      ],
    );
    final Runway r = d.runway!;
    expect(r.daysMeasured, 3, reason: 'only the three real days count');
    expect(r.dailyRate, closeTo(50, 0.001));
  });

  test('a move between his own accounts is not spending', () {
    final MoneyData d = _data(
      budget: 500,
      entries: <Entry>[
        _row(1, 50),
        _row(2, 50),
        _row(3, 50),
        // The same 400 in two of his pockets.
        _row(4, 400, type: 'xfer', cat: 'xfer', to: 'a1'),
      ],
    );
    expect(d.runway!.dailyRate, closeTo(50, 0.001));
    expect(
      d.biggestExpenses().any((Entry e) => e.amount == 400),
      isFalse,
      reason: 'a transfer is not one of his biggest payments',
    );
  });

  test('money that reaches the end says what is safe a day', () {
    final MoneyData d = _data(
      budget: 500,
      entries: <Entry>[_row(1, 10), _row(2, 10), _row(3, 10)],
      left: 5,
    );
    final Runway r = d.runway!;
    expect(r.reachesEnd, isTrue);
    expect(r.daysShort, 0);
    expect(r.safePerDay, greaterThan(0));
  });

  test('money that does not reach the end says how many days short', () {
    final MoneyData d = _data(
      budget: 300,
      entries: <Entry>[_row(1, 90), _row(2, 90), _row(3, 90)],
      left: 5,
    );
    final Runway r = d.runway!;
    expect(r.reachesEnd, isFalse);
    expect(r.daysShort, greaterThan(0));
    expect(r.safePerDay, 0);
  });

  test('a bill before the end is money already promised', () {
    final List<Entry> rows = <Entry>[_row(1, 10), _row(2, 10), _row(3, 10)];
    final MoneyData withoutBill = _data(budget: 500, entries: rows, left: 5);
    final DateTime now = DateTime.now();
    final MoneyData withBill = _data(
      budget: 500,
      entries: rows,
      left: 5,
      bills: <Bill>[
        Bill(
          id: 'b1',
          name: 'Internet',
          amount: 400,
          day: (now.day + 1).clamp(1, 28),
          accountId: 'a1',
          categoryId: 'food',
          startMonth: periodKeyOf(now, 1),
        ),
      ],
    );
    expect(
      withBill.runway!.safePerDay,
      lessThan(withoutBill.runway!.safePerDay),
    );
  });
}
