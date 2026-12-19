import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';

MoneyData _data(List<Account> accounts) => MoneyData(
  settings: Settings(),
  entries: <Entry>[],
  accounts: accounts,
  categories: <Category>[],
  budgets: <String, double>{},
  goals: <Goal>[],
  bills: <Bill>[],
  month: '2026-12',
);

void main() {
  test('a digit key matches as a whole run, never inside a longer number', () {
    final MoneyData d = _data(<Account>[
      Account(id: 'a', name: 'Card', keys: <String>['482']),
    ]);
    expect(d.matchAccount('charged on card 4821').account, isNull);
    expect(d.matchAccount('charged on card 482 today').account?.id, 'a');
  });

  test('a word key matches as a whole word, never inside another word', () {
    final MoneyData d = _data(<Account>[
      Account(id: 'a', name: 'CIB', keys: <String>['CIB']),
    ]);
    expect(d.matchAccount('CIBC: purchase of EGP 10').account, isNull);
    expect(d.matchAccount('CIB: purchase of EGP 10').account?.id, 'a');
  });

  test('the longer key wins when two accounts both name the message', () {
    final MoneyData d = _data(<Account>[
      Account(id: 'short', name: 'HSBC', keys: <String>['HSBC']),
      Account(id: 'long', name: 'HSBC Credit', keys: <String>['HSBC Credit']),
    ]);
    expect(
      d.matchAccount('HSBC Credit: purchase of EGP 300').account?.id,
      'long',
    );
  });

  test('digits beat a word of the same message', () {
    final MoneyData d = _data(<Account>[
      Account(id: 'byName', name: 'HSBC', keys: <String>['HSBC']),
      Account(id: 'byDigits', name: 'Card', keys: <String>['4821']),
    ]);
    expect(
      d.matchAccount('HSBC: purchase on card 4821').account?.id,
      'byDigits',
    );
  });

  test('two accounts naming it equally well is held, not guessed', () {
    final MoneyData d = _data(<Account>[
      Account(id: 'a', name: 'One', keys: <String>['HSBC']),
      Account(id: 'b', name: 'Two', keys: <String>['HSBC']),
    ]);
    final AccountMatch m = d.matchAccount('HSBC: purchase of EGP 300');
    expect(m.ambiguous, isTrue);
    expect(m.account, isNull);
  });

  test(
    'an account can carry several keys, and any of them lands the message',
    () {
      final MoneyData d = _data(<Account>[
        Account(
          id: 'a',
          name: 'Wallet',
          keys: <String>['Vodafone Cash', '01012345678'],
        ),
      ]);
      expect(d.matchAccount('Vodafone Cash: you paid EGP 50').account?.id, 'a');
      expect(
        d.matchAccount('transfer from 01012345678 of EGP 50').account?.id,
        'a',
      );
    },
  );
}
