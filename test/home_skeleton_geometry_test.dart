/// The shape and the page stand in the same place.
///
/// The tester's video: Home opened on grey blocks, then the blue card climbed
/// out from under them and the page settled somewhere else. The blocks were
/// never the size of the card - 186 against 242, no month switcher above it,
/// tiles 60 against 64 - so the page jumped the moment the account answered.
///
/// The rule these cases hold: every slot the skeleton draws sits exactly where
/// the real block sits, and the swap changes opacity only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/account_state.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  MoneyStore.readProfileOverride = () async => <String, dynamic>{
    'id': 'u1',
    'display_name': 'Ahmed',
  };
  s.data = MoneyData(
    settings: Settings(lang: 'en', currency: 'EGP', monthStart: 1),
    accounts: <Account>[
      Account(
        id: 'cib',
        name: 'CIB',
        kind: 'bank',
        currency: 'EGP',
        opening: 130,
      ),
    ],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'groceries', en: 'Groceries', ar: 'بقالة', group: 'food'),
      Category(id: 'income', en: 'Income', ar: 'الدخل'),
      Category(id: 'salary', en: 'Salary', ar: 'المرتب', group: 'income'),
    ],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[
      Entry(
        id: 'e1',
        date: '2026-12-02',
        amount: 30,
        type: 'out',
        accountId: 'cib',
        categoryId: 'groceries',
        merchant: 'Uber',
        time: '10:21',
        month: '2026-12',
      ),
    ],
    month: '2026-12',
  );
  return s;
}

Widget _host(MoneyStore store) {
  final MoneyStrings t = MoneyStrings('en');
  return MaterialApp(
    home: MoneyScope(
      palette: Palette.dark,
      strings: t,
      rtl: false,
      store: store,
      child: HomeScreenB(
        store: store,
        onOpenActivity: () {},
        onSelectTab: (int i) {},
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MoneyStore.pushOverride = null;
    MoneyStore.refreshOverride = null;
    MoneyStore.readProfileOverride = null;
  });

  testWidgets('the blocks stand exactly where the real ones stand', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    final Rect hero = tester.getRect(find.byKey(const Key('home-hero')));
    final Rect actions = tester.getRect(find.byKey(const Key('home-actions')));

    // The shape is what a phone with nothing local shows. With rows already
    // here, a read in the air draws the rows, not a skeleton over them.
    s.data.accounts.clear();
    s.data.entries.clear();
    s.accountLoading = true;
    await tester.pumpWidget(_host(s));
    await tester.pump();
    final Rect skelHero = tester.getRect(find.byKey(const Key('skel-hero')));
    final Rect skelActions = tester.getRect(
      find.byKey(const Key('skel-actions')),
    );
    final Rect skelMonth = tester.getRect(find.byKey(const Key('skel-month')));

    expect(skelHero.top, hero.top, reason: 'the card does not move up');
    expect(skelHero.height, hero.height, reason: 'and keeps its height');
    expect(skelActions.top, actions.top, reason: 'the tiles do not move');
    expect(skelActions.height, actions.height);
    expect(
      skelMonth.bottom,
      lessThan(skelHero.top),
      reason: 'the month switcher is above the card, not missing',
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the swap is a fade: nothing moves as the data lands', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MoneyStore s = await _store();
    // The shape is what a phone with nothing local shows. With rows already
    // here, a read in the air draws the rows, not a skeleton over them.
    final List<Account> keptAccounts = List<Account>.of(s.data.accounts);
    final List<Entry> keptEntries = List<Entry>.of(s.data.entries);
    s.data.accounts.clear();
    s.data.entries.clear();
    s.accountLoading = true;
    await tester.pumpWidget(_host(s));
    await tester.pump();
    final Rect before = tester.getRect(find.byKey(const Key('skel-hero')));

    // The account answered. The card arrives in the slot the shape held.
    s.data.accounts.addAll(keptAccounts);
    s.data.entries.addAll(keptEntries);
    s.accountLoading = false;
    await tester.pumpWidget(_host(s));
    await tester.pump();
    final Rect during = tester.getRect(find.byKey(const Key('home-hero')));
    expect(during.top, before.top, reason: 'same top, not a rise');
    expect(during.height, before.height);
    await tester.pumpAndSettle();
    expect(find.byType(Shimmer), findsNothing);
  });
}
