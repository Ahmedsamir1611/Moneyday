/// The plan's own arithmetic and the two writes he can make to it.
///
/// Paying is idempotent, un-paying is a correction, and the three numbers he
/// types are checked before a plan exists at all.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:moneyday/data/installment.dart';

Installment _plan() => const Installment(
      id: 'p1',
      name: 'Laptop',
      total: 36000,
      count: 12,
      firstMonth: '2027-01',
      dueDay: 5,
    );

void main() {
  test('paying a month moves the plan on and paying it twice changes nothing', () {
    final Installment once = _plan().payMonth('2027-01');
    final Installment twice = once.payMonth('2027-01');
    expect(once.paidCount, 1);
    expect(twice.paidMonths, <String>['2027-01']);
    expect(twice.next()!.number, 2);
    expect(twice.remaining, 33000);
  });

  test('un-paying gives the month back and nothing else', () {
    final Installment plan = _plan().payMonth('2027-01').payMonth('2027-02').unpayMonth('2027-01');
    expect(plan.paidMonths, <String>['2027-02']);
    expect(plan.next()!.number, 1, reason: 'January is the next unpaid payment again');
    expect(plan.remaining, 33000);
  });

  test('a plan is finished only when every payment is paid', () {
    Installment plan = _plan();
    for (final InstallmentPayment p in plan.schedule) {
      plan = plan.payMonth(p.month);
    }
    expect(plan.done, isTrue);
    expect(plan.remaining, 0);
    expect(plan.next(), isNull);
  });

  test('the three numbers are checked before a plan exists', () {
    expect(_plan().validate(), isEmpty);
    expect(_plan().copyWith(total: 0).validate(), 'total');
    expect(_plan().copyWith(count: 1).validate(), 'count');
    expect(_plan().copyWith(firstMonth: '2027').validate(), 'first');
    expect(_plan().copyWith(dueDay: 32).validate(), 'day');
    expect(_plan().copyWith(name: '  ').validate(), 'name');
  });

  test('the last payment absorbs the remainder on every total', () {
    for (final double total in <double>[100, 1000, 10000, 12345.67, 999.99]) {
      for (final int count in <int>[2, 3, 7, 12, 24]) {
        final Installment plan = Installment(
          id: 'x',
          name: 'x',
          total: total,
          count: count,
          firstMonth: '2027-01',
        );
        final double sum = plan.schedule
            .fold<double>(0, (double a, InstallmentPayment p) => a + p.amount);
        expect(sum, closeTo(total, 0.005), reason: '$total over $count payments');
      }
    }
  });
}
