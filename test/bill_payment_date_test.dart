/// Marking a bill paid must not rewrite a day that has already gone.
///
/// His QNB Loan bill was marked paid and an expense of 1,280.03 appeared dated
/// 1 December while he was paying it on the 18th, which moved that past day's
/// balance and today's with it - he watched his balance go from +149.15 to
/// -1,130.88. The money moves on the day he says it moved; a date already gone
/// is not written silently.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 25),
    accounts: <Account>[
      Account(
        id: 'qnb',
        name: 'QNB',
        kind: 'bank',
        currency: 'EGP',
        opening: 100000,
      ),
    ],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[
      Bill(
        id: 'b1',
        name: 'QNB Loan',
        amount: 1280.03,
        day: 1,
        categoryId: 'food',
      ),
    ],
    entries: <Entry>[],
    month: '2026-12',
  );
  return s;
}

String _today() {
  final DateTime n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a payment dated in the past is recorded today instead', () async {
    final MoneyStore s = await _store();
    final Entry e = (await s.payBill(
      s.data.bills.first,
      accountId: 'qnb',
      amount: 1280.03,
      date: '2026-12-01',
    ))!;
    expect(e.date, _today(), reason: 'a day already gone is not rewritten');
  });

  test('a payment dated today stays today', () async {
    final MoneyStore s = await _store();
    final Entry e = (await s.payBill(
      s.data.bills.first,
      accountId: 'qnb',
      amount: 1280.03,
      date: _today(),
    ))!;
    expect(e.date, _today());
  });

  test('the bill keeps its own due date', () async {
    final MoneyStore s = await _store();
    await s.payBill(
      s.data.bills.first,
      accountId: 'qnb',
      amount: 1280.03,
      date: '2026-12-01',
    );
    expect(
      s.data.bills.first.day,
      1,
      reason: 'the due day is the bill\'s, not the payment\'s',
    );
  });
}
