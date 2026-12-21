/// What a spoken sentence fills in, in the two languages he speaks.
///
/// These are the sentences he actually says, not tidy ones: Egyptian Arabic
/// with its number words run together, and English the way a person talks to a
/// phone. The web app read both without the app language being switched, and
/// this is the port of that reader.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/voice_parse.dart';

SpokenEntry said(
  String text, {
  List<String> cats = const <String>[
    'groceries',
    'restaurants',
    'coffee',
    'delivery',
    'fuel',
    'taxi',
    'pharmacy',
    'doctor',
    'electricity',
    'water',
    'internet',
    'mobile',
    'rent',
    'gym',
  ],
  List<MapEntry<String, String>> accounts =
      const <MapEntry<String, String>>[],
}) =>
    spokenEntry(
      text,
      today: DateTime(2026, 12, 22, 9, 30),
      categoryIds: cats,
      accountNames: accounts,
    );

void main() {
  test('an Arabic sentence fills the amount and the category', () {
    final SpokenEntry r = said('خمسة وسبعين جنيه من بقالة');
    expect(r.amount, 75);
    expect(r.type, 'out');
    expect(r.categoryId, 'groceries');
  });

  test('hundreds and tens said the Egyptian way', () {
    expect(said('صرفت مية وخمسين جنيه في مطعم').amount, 150);
    expect(said('صرفت مية وخمسين جنيه في مطعم').categoryId, 'restaurants');
    expect(said('قهوة بتمانين جنيه').amount, 80);
    expect(said('قهوة بتمانين جنيه').categoryId, 'coffee');
  });

  test('a thousand spoken as a word', () {
    final SpokenEntry r = said('دفعت الفين جنيه في صيدلية');
    expect(r.amount, 2000);
    expect(r.categoryId, 'pharmacy');
  });

  test('an income sentence is money in, and it is not a transfer', () {
    final SpokenEntry r = said('قبضت مرتب خمسة تلاف جنيه');
    expect(r.amount, 5000);
    expect(r.type, 'in');
    expect(r.transfer, isFalse);
  });

  test('English fills the same fields without the app changing language', () {
    final SpokenEntry r = said('spent seventy five pounds at the supermarket');
    expect(r.amount, 75);
    expect(r.type, 'out');
    expect(r.categoryId, 'groceries');
  });

  test('English income', () {
    final SpokenEntry r = said('received my salary five thousand pounds');
    expect(r.amount, 5000);
    expect(r.type, 'in');
  });

  test('digits work in either language', () {
    expect(said('٢٥٠ جنيه بنزين').amount, 250);
    expect(said('٢٥٠ جنيه بنزين').categoryId, 'fuel');
    expect(said('paid 250 pounds for petrol').amount, 250);
  });

  test('the account it names is the account it picks', () {
    final SpokenEntry r = said(
      'صرفت ٩٥ جنيه من CIB',
      accounts: <MapEntry<String, String>>[
        const MapEntry<String, String>('acc-cib', 'CIB'),
        const MapEntry<String, String>('acc-cash', 'Cash'),
      ],
    );
    expect(r.amount, 95);
    expect(r.accountId, 'acc-cib');
  });

  test('an account it does not name is left alone', () {
    final SpokenEntry r = said(
      'صرفت ٩٥ جنيه',
      accounts: <MapEntry<String, String>>[
        const MapEntry<String, String>('acc-cib', 'CIB'),
      ],
    );
    expect(r.accountId, isEmpty);
  });

  test('a category the account does not have is not suggested', () {
    final SpokenEntry r = said(
      'خمسة وسبعين جنيه من بقالة',
      cats: const <String>['restaurants'],
    );
    expect(r.categoryId, isEmpty);
  });

  test('a sentence with no figure fills no amount', () {
    final SpokenEntry r = said('اشتريت حاجات من السوبر ماركت');
    expect(r.amount, isNull);
    expect(r.categoryId, 'groceries');
  });

  test('two figures and no currency word: the first is used and flagged', () {
    final SpokenEntry r = said('صرفت ١٠٠ و ٢٠٠');
    expect(r.amount, 100);
    expect(r.ambiguous, isTrue);
  });

  test('the figure carrying the currency word wins over one that does not', () {
    // "صرفت ١٠٠ و ٢٠٠ جنيه": the 200 is the money because the sentence puts
    // the pound against it, and the other number is not guessed at.
    final SpokenEntry r = said('صرفت ١٠٠ و ٢٠٠ جنيه');
    expect(r.amount, 200);
    expect(r.ambiguous, isFalse);
  });
}
