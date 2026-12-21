/// Everything he can see without being in the app's own screens: the daily
/// nudge, the bill notices and the automation's notice. Each one in both
/// languages, because an Arabic interface that sends English notifications is
/// a defect, not a preference.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/auto_notice.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/reminders.dart';

bool _hasArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the daily nudge is written in the app language', () {
    expect(_hasArabic(Reminders.dailyBody('ar')), isTrue);
    expect(_hasArabic(Reminders.dailyTitle('ar')), isTrue);
    expect(_hasArabic(Reminders.dailyBody('en')), isFalse);
    expect(Reminders.dailyBody('en'), contains('spending'));
    // Two different strings, not the same one twice.
    expect(Reminders.dailyBody('ar'), isNot(Reminders.dailyBody('en')));
  });

  test('a bill notice is written in the app language', () {
    final DateTime now = DateTime(2026, 12, 20, 8);
    final List<Bill> bills = <Bill>[
      Bill(id: 'b1', name: 'Internet', amount: 450, day: 21),
    ];
    final BillNotice en = Reminders.billNotices(bills, now, lang: 'en').first;
    final BillNotice ar = Reminders.billNotices(bills, now, lang: 'ar').first;
    expect(_hasArabic(en.body), isFalse);
    expect(_hasArabic(ar.body), isTrue);
    expect(_hasArabic(ar.title), isTrue);
    expect(ar.body, contains('Internet'), reason: 'his own bill name is kept');
    expect(ar.when, en.when, reason: 'the language does not move the time');
  });

  test('the automation notice is written in the app language', () {
    final List<Wrote> one = <Wrote>[
      const Wrote(
        merchant: 'SHOP',
        amount: 240,
        currency: 'EGP',
        account: 'Test Bank',
      ),
    ];
    expect(_hasArabic(AutoNotice.titleFor(one, false)), isFalse);
    expect(_hasArabic(AutoNotice.titleFor(one, true)), isTrue);
    expect(_hasArabic(AutoNotice.bodyFor(one, true)), isTrue);
    final List<Wrote> many = <Wrote>[
      for (int i = 0; i < 5; i++)
        const Wrote(
          merchant: 'SHOP',
          amount: 10,
          currency: 'EGP',
          account: 'Test Bank',
        ),
    ];
    // The count is the title, and it is the part that carries the language.
    // The body is now one line per transaction: the shop, the amount and the
    // account, and those are names he chose, so they are not translated.
    expect(_hasArabic(AutoNotice.titleFor(many, true)), isTrue);
    expect(_hasArabic(AutoNotice.titleFor(many, false)), isFalse);
    final String body = AutoNotice.bodyFor(many, false);
    expect(body.split('\n').length, 5);
    expect(body, contains('Test Bank'));
    expect(AutoNotice.bodyFor(many, true).split('\n').length, 5);
  });
}
