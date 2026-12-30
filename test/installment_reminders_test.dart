/// The third reminder family, and the two that were already there.
///
/// Adding installments must not move a bill's slot or a daily nudge's hour, and
/// an installment must speak once, before the payment, and then keep quiet.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:moneyday/data/installment.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';

Installment _plan({
  String first = '2027-01',
  int count = 12,
  int dueDay = 5,
  List<String> paid = const <String>[],
  bool paused = false,
}) =>
    Installment(
      id: 'p1',
      name: 'Laptop',
      total: 36000,
      count: count,
      firstMonth: first,
      dueDay: dueDay,
      paidMonths: paid,
      paused: paused,
    );

void main() {
  test('the money adds up: twelve payments sum to the total to the piaster', () {
    const Installment odd = Installment(
      id: 'p',
      name: 'odd',
      total: 10000,
      count: 3,
      firstMonth: '2027-01',
    );
    final double sum = odd.schedule.fold<double>(0, (double a, InstallmentPayment p) => a + p.amount);
    expect(sum, 10000);
    expect(odd.schedule.first.amount, 3333.33);
    expect(odd.schedule.last.amount, 3333.34, reason: 'the last payment takes the remainder');
  });

  test('a plan speaks three days before its next payment, at nine', () {
    final List<BillNotice> notes = Reminders.installmentNotices(
      <Installment>[_plan()],
      DateTime(2026, 12, 20, 12),
    );
    expect(notes, hasLength(1));
    expect(notes.single.when, DateTime(2027, 1, 2, 9), reason: '5 Jan minus three days');
    expect(notes.single.body, contains('3,000'));
  });

  test('a paid payment is silent, and the next one speaks', () {
    final List<BillNotice> notes = Reminders.installmentNotices(
      <Installment>[_plan(paid: <String>['2027-01'])],
      DateTime(2026, 12, 20, 12),
    );
    expect(notes.single.when, DateTime(2027, 2, 2, 9), reason: 'the February payment');
  });

  test('a finished plan and a paused plan say nothing', () {
    final List<String> all = <String>[
      for (int m = 1; m <= 12; m++) '2027-${m.toString().padLeft(2, '0')}',
    ];
    expect(
      Reminders.installmentNotices(<Installment>[_plan(paid: all)], DateTime(2026, 12, 20)),
      isEmpty,
    );
    expect(
      Reminders.installmentNotices(<Installment>[_plan(paused: true)], DateTime(2026, 12, 20)),
      isEmpty,
    );
  });

  test('a payment already past its date gets one morning nudge, not a stream', () {
    final List<BillNotice> notes = Reminders.installmentNotices(
      <Installment>[_plan()],
      DateTime(2027, 1, 8, 12),
    );
    expect(notes.single.when, DateTime(2027, 1, 9, 9));
    expect(notes.single.title.toLowerCase(), contains('unpaid'));
  });

  test('the day is clamped to the month, so a plan on the 31st survives February', () {
    final Installment plan = _plan(first: '2027-01', count: 3, dueDay: 31);
    final List<int> days = plan.schedule.map((InstallmentPayment p) => p.day).toList();
    expect(days, <int>[31, 28, 31]);
  });

  test('the three families keep their own slots and the old two are unchanged', () {
    final Bill bill = Bill(id: 'b1', name: 'Internet', amount: 500, day: 25);
    final DateTime now = DateTime(2026, 12, 20, 12);

    final List<BillNotice> billsOnly = Reminders.billNotices(<Bill>[bill], now);
    final List<BillNotice> billsWithPlans =
        Reminders.billNotices(<Bill>[bill], now, monthStart: 1);
    final List<BillNotice> plans = Reminders.installmentNotices(<Installment>[_plan()], now);

    expect(billsWithPlans.map((BillNotice n) => n.id), billsOnly.map((BillNotice n) => n.id),
        reason: 'a bill keeps the slot it had before installments existed');
    expect(billsWithPlans.single.when, billsOnly.single.when);
    expect(billsWithPlans.single.body, billsOnly.single.body);

    // No slot is shared between the three families.
    final Set<int> ids = <int>{
      ...billsWithPlans.map((BillNotice n) => n.id),
      ...plans.map((BillNotice n) => n.id),
      for (int i = 0; i < Reminders.hours.length; i++) 4100 + i,
    };
    expect(ids.length, billsWithPlans.length + plans.length + Reminders.hours.length);
    expect(plans.single.id, greaterThanOrEqualTo(4400));
  });
}

void _payTests() {}
