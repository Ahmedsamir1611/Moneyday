/// The card at the top of the automation page, in the three states the phone
/// can actually be in. The tester's screen showed "Permission granted" above a
/// red warning that the reader was not safe, and he read the contradiction
/// first. The title is the phone's answer now, not a fixed string.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/sms_inbox.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/automation_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store({String lang = 'ar'}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = lang;
  s.data = MoneyData(
    settings: Settings(lang: lang),
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 100)],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

bool _iconsLoaded = false;

Future<void> _loadFonts() async {
  const Map<String, List<String>> faces = <String, List<String>>{
    'Plex': <String>[
      'assets/fonts/IBMPlexSans-Regular.ttf',
      'assets/fonts/IBMPlexSans-Medium.ttf',
      'assets/fonts/IBMPlexSans-SemiBold.ttf',
      'assets/fonts/IBMPlexSans-Bold.ttf',
    ],
    'PlexArabic': <String>['assets/fonts/IBMPlexSansArabic-Bold.ttf'],
  };
  for (final MapEntry<String, List<String>> e in faces.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String file in e.value) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
  // The icon font lives in the Flutter SDK, not in the app's assets, and the
  // test renderer has none of its own: without it every icon is a box.
  const String icons =
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    final FontLoader loader = FontLoader('MaterialIcons')
      ..addFont(
        File(icons)
            .readAsBytes()
            .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)),
      );
    await loader.load();
    _iconsLoaded = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  // The phone's answer, as the channel gives it. Every state below is read
  // from this map, so nothing in the test sets the app's idea of the phone.
  Map<String, Object?> phone = <String, Object?>{};

  setUp(() {
    phone = <String, Object?>{
      'exempt': false,
      'canAsk': true,
      'permission': true,
      'receive': true,
      'manufacturer': 'xiaomi',
      'model': 'M2101K7AG',
      'notifications': true,
      'vendor': true,
      'serviceError': '',
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('moneyday/sms'), (
          MethodCall call,
        ) async {
          if (call.method == 'batteryState') return phone;
          if (call.method == 'permission') return phone['permission'];
          if (call.method == 'requestBatteryExemption') return 'dialog';
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('moneyday/sms'), null);
    SmsInbox.granted = false;
    SmsInbox.batteryExempt = false;
    SmsInbox.canReceive = false;
  });

  Future<void> open(WidgetTester tester, MoneyStore store) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('ar'),
          rtl: true,
          store: store,
          child: Builder(
            builder: (BuildContext c) => TextButton(
              onPressed: () => showAutomationPage(c, store: store),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a phone that will not hand over a new message says so', (
    WidgetTester tester,
  ) async {
    // The permission to walk the inbox and the permission to be handed a
    // message as it arrives are two grants. The card said "Permission granted"
    // over a reader that was never handed anything, so it now names the one
    // that is missing.
    phone['receive'] = false;
    final MoneyStore store = await _store();
    final b = store.auto.ensure('qnb', en: 'QNB');
    b.accountId = 'a1';
    b.sms = true;
    await open(tester, store);
    expect(find.text(MoneyStrings('ar').smsNoReceive), findsOneWidget);
  });

  testWidgets('and says nothing when it will', (WidgetTester tester) async {
    final MoneyStore store = await _store();
    final b = store.auto.ensure('qnb', en: 'QNB');
    b.accountId = 'a1';
    b.sms = true;
    await open(tester, store);
    expect(find.text(MoneyStrings('ar').smsNoReceive), findsNothing);
  });

  testWidgets('a failed background write is on the page in its own words', (
    WidgetTester tester,
  ) async {
    // The failure was the one fact never written down: six messages handed
    // over, no rows, and nothing on the screen to say why. The page carries
    // how many were waiting, how many were written, whether there was a
    // session, and the failure's own sentence.
    final MoneyStore store = await _store();
    final b = store.auto.ensure('qnb', en: 'QNB');
    b.accountId = 'a1';
    b.sms = true;
    store.lastWriteAt = DateTime(2026, 12, 22, 7, 11);
    store.lastQueueSeen = 6;
    store.lastWriteWrote = 0;
    store.lastWriteHadSession = false;
    store.lastWriteError = 'MissingPluginException: no implementation found';
    await open(tester, store);
    expect(
      find.textContaining('MissingPluginException', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('بدون جلسة', findRichText: true), findsOneWidget);
  });

  Future<MoneyStore> armed() async {
    final MoneyStore store = await _store();
    final b = store.auto.ensure('qnb', en: 'QNB');
    b.accountId = 'a1';
    b.sms = true;
    return store;
  }

  testWidgets('granted but not exempt says both, and never just granted', (
    WidgetTester tester,
  ) async {
    final MoneyStrings t = MoneyStrings('ar');
    final MoneyStore store = await armed();
    await open(tester, store);

    expect(SmsInbox.granted, isTrue, reason: 'the phone says it is granted');
    expect(find.text(t.smsGrantedNotExempt), findsOneWidget);
    expect(find.text(t.smsGranted), findsNothing);
    expect(find.text(t.smsBatteryAllow), findsOneWidget);
    // The maker's own screen is offered: the system list does not hold the app
    // on this phone, which is why the warning kept coming back.
    expect(find.text(t.smsVendorSettings), findsOneWidget);

    if (_iconsLoaded) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/automation_permission_limited_ar.png'),
      );
    }
  });

  testWidgets('the exemption granted removes the warning and its button', (
    WidgetTester tester,
  ) async {
    final MoneyStrings t = MoneyStrings('ar');
    final MoneyStore store = await armed();
    await open(tester, store);
    expect(find.text(t.smsBatteryAllow), findsOneWidget);

    // He allowed it in the system dialog and came back. The page asks the phone
    // again instead of trusting what it drew a moment ago.
    phone = <String, Object?>{...phone, 'exempt': true};
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text(t.smsGranted), findsOneWidget);
    expect(find.text(t.smsGrantedNotExempt), findsNothing);
    expect(find.text(t.smsBatteryAllow), findsNothing);
    expect(find.text(t.smsVendorSettings), findsNothing);

    if (!_iconsLoaded) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/automation_permission_ok_ar.png'),
    );
  });

  testWidgets('the permission not granted is never drawn as granted', (
    WidgetTester tester,
  ) async {
    final MoneyStrings t = MoneyStrings('ar');
    phone = <String, Object?>{...phone, 'permission': false};
    final MoneyStore store = await armed();
    await open(tester, store);
    expect(find.text(t.smsGranted), findsNothing);
    expect(find.text(t.smsGrantedNotExempt), findsNothing);
  });

}
