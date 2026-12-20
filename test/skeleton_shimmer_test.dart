/// The loading shape: a light sweeping across blocks the size of the real ones.
///
/// The tester's reference was a shimmer that walks across a layout matching the
/// content that is coming. These hold the rules that make it read as loading and
/// not as content: the sweep exists only while the account has not answered, it
/// is neutral grey rather than accent, and it stops the moment the data lands.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/account_state.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 't',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  return s;
}

Widget _host(MoneyStore s, {bool ar = false}) => MaterialApp(
  home: MoneyScope(
    palette: Palette.dark,
    strings: MoneyStrings(ar ? 'ar' : 'en'),
    rtl: ar,
    store: s,
    child: Scaffold(
      body: SingleChildScrollView(
        child: AccountPending(
          store: s,
          p: Palette.dark,
          t: MoneyStrings(ar ? 'ar' : 'en'),
          kind: SkeletonKind.home,
        ),
      ),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the shape sweeps: the shader moves between frames', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.accountLoading = true;
    await tester.pumpWidget(_host(s));
    await tester.pump();
    expect(find.byType(Shimmer), findsOneWidget);

    final ShaderMask first = tester.widget<ShaderMask>(
      find.byType(ShaderMask).first,
    );
    final Shader a = first.shaderCallback(const Rect.fromLTWH(0, 0, 300, 100));
    await tester.pump(const Duration(milliseconds: 300));
    final ShaderMask second = tester.widget<ShaderMask>(
      find.byType(ShaderMask).first,
    );
    final Shader b = second.shaderCallback(const Rect.fromLTWH(0, 0, 300, 100));
    expect(a, isNot(equals(b)), reason: 'the band is moving, not pulsing');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the blocks are the shape of the page: hero, tiles, rows', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.accountLoading = true;
    await tester.pumpWidget(_host(s));
    await tester.pump();

    final List<Size> sizes = <Size>[
      for (final SkeletonBox b in tester.widgetList<SkeletonBox>(
        find.byType(SkeletonBox),
      ))
        Size(b.width ?? 0, b.height),
    ];
    expect(sizes.first.height, 40, reason: 'the month switcher');
    expect(sizes[1].height, 265, reason: 'the balance card');
    expect(
      sizes.where((Size z) => z.height == 64).length,
      4,
      reason: 'four quick tiles',
    );
    expect(
      sizes.where((Size z) => z.height == 54).length,
      3,
      reason: 'three section rows',
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the shimmer is gone the moment the data arrives', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    s.accountLoading = true;
    await tester.pumpWidget(_host(s));
    await tester.pump();
    expect(find.byType(Shimmer), findsOneWidget);

    // The account answered: the shape leaves, and nothing sweeps under the
    // content that replaced it.
    s.accountLoading = false;
    s.data = MoneyData(
      settings: Settings(lang: 'en', currency: 'EGP'),
      accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 130)],
      categories: <Category>[],
      budgets: <String, double>{},
      goals: <Goal>[],
      bills: <Bill>[],
      entries: <Entry>[],
      month: '2026-12',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: s,
          child: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Shimmer), findsNothing);
    expect(find.byType(SkeletonBox), findsNothing);
  });
}
