/// Renders of the two screens that were matched to the sign-in one: the sign-up
/// form and the verify-email step, at 364 pt dark, in the numbers the design
/// side gave.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/verify.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/signin_page.dart';
import 'package:moneyday/screens/verify_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons).readAsBytes().then(
          (List<int> b) => ByteData.view(Uint8List.fromList(b).buffer),
        ),
      );
    await loader.load();
  }
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

/// A verifier that says a code was sent, so the code state can be drawn.
class _Stub implements EmailVerifier {
  const _Stub();

  @override
  Future<VerifyResult> requestCode(String address) async =>
      const VerifyResult(VerifyState.codeSent, retryAfter: 45);

  @override
  Future<VerifyResult> submitCode(String address, String code) async =>
      const VerifyResult(VerifyState.refused, message: 'stub');

  @override
  Future<VerifyResult> status(String address) async =>
      const VerifyResult(VerifyState.none);
}

Future<MoneyStore> _store(String lang) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  store.uiLang = lang;
  store.data = MoneyData(
    settings: Settings(monthStart: 25, email: 'you@example.com'),
    accounts: <Account>[Account(id: 'a1', name: 'CIB', currency: 'EGP')],
    categories: <Category>[],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return store;
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1092, 2400);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 132, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 132, bottom: 102);
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('the sign-up form, dark', (WidgetTester tester) async {
    if (Platform.environment['FLOW_CAPTURE'] != '1') return;
    _phone(tester);
    final MoneyStore store = await _store('en');
    await (await SharedPreferences.getInstance())
        .setString(SignInPage.lastMethodKey, 'email');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: SignInPage(store: store, gate: true),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/brand/app_icon.png'),
        tester.element(find.byType(SignInPage)),
      );
    });
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Continue with email'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('New here? Create an account'));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(SignInPage),
      matchesGoldenFile('goldens/signup_en_dark.png'),
    );
  });

  testWidgets('the verify step, code sent, dark', (WidgetTester tester) async {
    if (Platform.environment['FLOW_CAPTURE'] != '1') return;
    _phone(tester);
    final MoneyStore store = await _store('en');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('en'),
          rtl: false,
          store: store,
          child: Builder(
            builder: (BuildContext c) => Scaffold(
              backgroundColor: Palette.dark.canvas,
              body: Center(
                child: TextButton(
                  onPressed: () => showVerifyPage(
                    c,
                    store: store,
                    verifier: const _Stub(),
                    gate: true,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/brand/app_icon.png'),
        tester.element(find.byType(Scaffold).last),
      );
    });
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Send code'));
    await tester.pump(const Duration(milliseconds: 400));
    if (Platform.environment['FLOW_MEASURE'] == '1') {
      void show(String what, Finder f) {
        if (f.evaluate().isEmpty) {
          // ignore: avoid_print
          print('$what: not found');
          return;
        }
        final Rect r = tester.getRect(f.first);
        // ignore: avoid_print
        print('$what: top ${r.top.toStringAsFixed(1)} bottom '
            '${r.bottom.toStringAsFixed(1)} left ${r.left.toStringAsFixed(1)}');
      }

      show('close', find.byIcon(Icons.close_rounded));
      show('title', find.text('Verify your email'));
      show('email label', find.text('EMAIL'));
      show('address', find.text('you@example.com'));
      show('code label', find.text('CODE'));
      show('button', find.text('Confirm code'));
      show('later', find.text('Do it later'));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/otp_en_dark.png'),
    );
  });
}
