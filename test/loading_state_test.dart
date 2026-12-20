/// Nothing says "you have nothing" before the account has answered.
///
/// The tester opened the app and read "No accounts yet" for a moment while his
/// account was still on its way. The data was there; the first frame was drawn
/// before the read came back. A screen now draws a shape, and if the read fails
/// it says so with a retry - never an empty state.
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
  return s;
}

Widget _host(MoneyStore store, {bool ar = false}) {
  final MoneyStrings t = MoneyStrings(ar ? 'ar' : 'en');
  return MaterialApp(
    home: MoneyScope(
      palette: Palette.light,
      strings: t,
      rtl: ar,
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

  testWidgets('while the account is loading, Home shows a shape', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.accountLoading = true;
    await tester.pumpWidget(_host(s));
    await tester.pump();

    expect(find.byType(AccountPending), findsOneWidget);
    expect(
      find.text('No accounts yet'),
      findsNothing,
      reason: 'the read has not answered, so the app knows nothing yet',
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a read that failed says so, with a retry', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.accountLoading = false;
    s.accountLoadError = 'accounts: the request timed out';
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();

    expect(find.text('Could not load your account'), findsOneWidget);
    expect(find.text('accounts: the request timed out'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('No accounts yet'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('once the account answered, an empty ledger is his truth', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.accountLoading = false;
    s.accountLoadError = '';
    s.data = MoneyData(
      settings: Settings(lang: 'en', currency: 'EGP'),
      accounts: <Account>[],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
      month: '2026-12',
    );
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();

    expect(find.byType(AccountPending), findsNothing);
    expect(find.text('No accounts yet'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
