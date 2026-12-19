/// The account page: it reads first, and a row edits only itself.
///
/// The defect behind this page: opening the account greeted him with "write
/// your name and phone" every time, so a page he had already filled in kept
/// asking. It now opens as a reading page - a header with his initials, name
/// and address, then one row per field - and a row opens a sheet for its own
/// field alone. There is no page-wide form and no global Edit.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart' as ledger;
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store({
  String name = '',
  String phone = '',
  String lang = 'en',
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  await s.setLang(lang);
  if (name.isNotEmpty || phone.isNotEmpty) {
    await s.setProfile(name: name, phone: phone);
  }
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
      child: ProfilePage(store: store),
    ),
  );
}

Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('it opens as a reading page, with no field open', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(
      name: 'Ahmed Samir',
      phone: '01000000000',
    );
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(
      find.text('Ahmed Samir'),
      findsNWidgets(2),
      reason: 'the header and the Name row',
    );
    expect(find.text('01000000000'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    await _drain(tester);
  });

  testWidgets('an empty value reads as an invitation, not a blank form', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(find.text('Add your name'), findsWidgets);
    expect(find.text('Add your phone'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await _drain(tester);
  });

  testWidgets('a row opens its own sheet and Save puts the value on the row', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'Ahmed');
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ahmed').last);
    await tester.pumpAndSettle();
    expect(
      find.byType(TextField),
      findsOneWidget,
      reason: 'one field, not a form',
    );
    await tester.enterText(find.byType(TextField), 'Ahmed Samir');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Ahmed Samir'), findsNWidgets(2));
    expect(find.byType(TextField), findsNothing, reason: 'back to reading');
    await _drain(tester);
  });

  testWidgets('what a row saves goes to the account, and nothing to the disk', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'Ahmed');
    final List<ledger.Row> sent = <ledger.Row>[];
    MoneyStore.readProfileOverride = () async => <String, dynamic>{
      'id': 'u1',
      'display_name': 'Ahmed',
      'name_en': null,
      'phone': null,
      'avatar_path': null,
      'lang': 'en',
      'country': 'EG',
      'currency': 'EGP',
      'theme': 'dark',
      'accent': 'indigo',
      'month_start': 1,
    };
    MoneyStore.saveProfileOverride = (ledger.Row patch) async =>
        sent.add(patch);
    await s.pullProfile();
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ahmed').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ahmed Samir');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(sent, isNotEmpty, reason: 'the name went to the account');
    expect(sent.last['display_name'], 'Ahmed Samir');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(MoneyStore.kProfile),
      isNull,
      reason: 'and nothing of his stays on the phone',
    );
    MoneyStore.readProfileOverride = null;
    MoneyStore.saveProfileOverride = null;
    await _drain(tester);
  });

  testWidgets('the address row does not open anything', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'Ahmed');
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Email'));
    await tester.pumpAndSettle();
    expect(
      find.byType(TextField),
      findsNothing,
      reason: 'the address is not edited here',
    );
    await _drain(tester);
  });

  testWidgets('one name field, and the second is a quiet line', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'Ahmed Samir');
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(find.text('Name'), findsOneWidget);
    expect(
      find.text('Name in English'),
      findsNothing,
      reason: 'not a second empty field',
    );
    expect(find.text('A different name in the other language'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await _drain(tester);
  });

  testWidgets('a second name he wrote stands as its own row', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'أحمد سمير');
    await s.setProfile(nameEn: 'Ahmed Samir');
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(find.text('Name in English'), findsOneWidget);
    expect(find.text('Ahmed Samir'), findsOneWidget);
    expect(find.text('A different name in the other language'), findsNothing);
    await _drain(tester);
  });

  testWidgets('the quiet line opens the second name, and Save keeps it', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'Ahmed');
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A different name in the other language'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Ahmed Samir');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Name in English'), findsOneWidget);
    expect(s.data.settings.nameEn, 'Ahmed Samir');
    expect(s.data.settings.name, 'Ahmed');
    await _drain(tester);
  });

  testWidgets('Arabic reads the same page in Arabic', (
    WidgetTester tester,
  ) async {
    final MoneyStore s = await _store(name: 'أحمد سمير', lang: 'ar');
    await tester.pumpWidget(_host(s, ar: true));
    await tester.pumpAndSettle();
    expect(find.text('الملف'), findsOneWidget);
    expect(find.text('الاسم'), findsOneWidget);
    expect(find.text('أحمد سمير'), findsNWidgets(2));
    await _drain(tester);
  });
}
