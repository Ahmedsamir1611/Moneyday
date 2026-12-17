/// Pull down anywhere and the screen reads the account again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a pull reads the account and says when it last did', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
      MoneyStore.kToken: 'token-for-tests',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    s.data.accounts.clear();
    s.data.entries.clear();
    s.data.accounts.add(Account(id: 'a1', name: 'Cash', kind: 'cash'));
    int pulls = 0;
    MoneyStore.refreshOverride = () async {
      pulls++;
      return null;
    };
    MoneyStore.pushOverride = () async => null;
    addTearDown(() {
      MoneyStore.refreshOverride = null;
      MoneyStore.pushOverride = null;
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Shell(
          store: s,
          palette: Palette.dark,
          strings: MoneyStrings('en'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(s.lastSyncedAt, isNull);
    await tester.fling(find.byType(ListView).first, const Offset(0, 320), 1200);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(pulls, 1, reason: 'the pull reached the account');
    expect(s.lastSyncedAt, isNotNull, reason: 'and it says when');

    // Let the background write's debounce fire so the test ends with no timer
    // still waiting.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
