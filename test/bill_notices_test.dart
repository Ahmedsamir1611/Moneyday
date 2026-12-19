import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';

Bill bill({
  String name = 'Rent',
  int day = 20,
  List<String> paid = const <String>[],
  bool paused = false,
  String skipped = '',
}) => Bill(
  id: 'b1',
  name: name,
  amount: 4500,
  day: day,
  paidMonths: paid,
  paused: paused,
  skippedMonth: skipped,
);

void main() {
  test('a bill speaks on its due date at nine, not before', () {
    final DateTime now = DateTime(2026, 12, 16, 10);
    final List<BillNotice> n = Reminders.billNotices(<Bill>[bill()], now);
    expect(n.length, 1);
    expect(n.single.when, DateTime(2026, 12, 20, 9));
    expect(n.single.title, 'Bill due today');
    expect(n.single.body, contains('Rent'));
    expect(n.single.body, contains('4,500'));
  });

  test('due today after nine already went by: one nudge the next morning', () {
    final DateTime now = DateTime(2026, 12, 20, 10, 30);
    final List<BillNotice> n = Reminders.billNotices(<Bill>[bill()], now);
    expect(n.single.when, DateTime(2026, 12, 21, 9));
    expect(n.single.title, 'A bill is still unpaid');
  });

  test('the morning nudge is the only one: the next day stays quiet', () {
    final DateTime now = DateTime(2026, 12, 22, 10);
    final List<BillNotice> n = Reminders.billNotices(<Bill>[bill()], now);
    expect(
      n,
      isEmpty,
      reason: 'it had its one morning; next month is a new bill',
    );
  });

  test('a paid bill, a paused one and a skipped month say nothing', () {
    final DateTime now = DateTime(2026, 12, 16, 10);
    expect(
      Reminders.billNotices(<Bill>[
        bill(paid: <String>['2026-12']),
      ], now),
      isEmpty,
    );
    expect(Reminders.billNotices(<Bill>[bill(paused: true)], now), isEmpty);
    expect(
      Reminders.billNotices(<Bill>[bill(skipped: '2026-12')], now),
      isEmpty,
    );
  });

  test('the wording follows the language he reads', () {
    final DateTime now = DateTime(2026, 12, 16, 10);
    final List<BillNotice> ar = Reminders.billNotices(
      <Bill>[bill()],
      now,
      lang: 'ar',
    );
    expect(ar.single.title, 'فاتورة مستحقة النهاردة');
    expect(ar.single.body, contains('مستحقة النهاردة'));
  });

  test('the logging nudge is 11, 15 and 19 and nothing overnight', () {
    expect(Reminders.hours, <int>[11, 15, 19]);
    final DateTime now = DateTime(2026, 12, 16, 20);
    expect(Reminders.nextFrom(now), DateTime(2026, 12, 17, 11));
  });
}
