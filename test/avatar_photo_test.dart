/// The avatar's picture: the circle draws the stored photo when the attachment
/// store has bytes under the key, and the initials when it does not.
///
/// The store is a method channel to the phone, so the test answers that channel
/// the way the phone would. The web review build has no attachment store at
/// all, which is why this state is proven here rather than in a screenshot.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A 2x2 PNG: the smallest thing that decodes, so the test proves the picture is
// drawn rather than proving a particular photograph.
const List<int> _png = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x02,
  0x00,
  0x00,
  0x00,
  0x02,
  0x08,
  0x02,
  0x00,
  0x00,
  0x00,
  0xFD,
  0xD4,
  0x9A,
  0x73,
  0x00,
  0x00,
  0x00,
  0x16,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x62,
  0x60,
  0x60,
  0x60,
  0xF8,
  0xCF,
  0xC0,
  0xF0,
  0x1F,
  0x00,
  0x00,
  0x04,
  0x00,
  0x01,
  0xFF,
  0x9F,
  0x0E,
  0x0C,
  0xE4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

Future<MoneyStore> _store({String avatar = ''}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token-for-tests',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  await s.setProfile(name: 'Ahmed Samir', phone: '01000000000');
  if (avatar.isNotEmpty) await s.setAvatar(avatar);
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final MethodChannel channel = const MethodChannel('moneyday/files');

  void answerWith(List<int>? bytes) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'readAttachment') {
            final Map<Object?, Object?> args =
                call.arguments as Map<Object?, Object?>;
            if (args['key'] == 'key-photo' && bytes != null) {
              return Uint8List.fromList(bytes);
            }
            return null;
          }
          return null;
        });
  }

  Widget host(MoneyStore store, Widget child) {
    final MoneyStrings t = MoneyStrings('en');
    return MaterialApp(
      home: MoneyScope(
        palette: Palette.light,
        strings: t,
        rtl: false,
        store: store,
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  testWidgets('the header circle draws the stored picture', (
    WidgetTester tester,
  ) async {
    answerWith(_png);
    final MoneyStore s = await _store(avatar: 'key-photo');
    await tester.pumpWidget(host(s, const ProfileButton()));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('AS'), findsNothing, reason: 'the initials step aside');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('with nothing under the key the circle falls back to initials', (
    WidgetTester tester,
  ) async {
    answerWith(null);
    final MoneyStore s = await _store(avatar: 'key-photo');
    await tester.pumpWidget(host(s, const ProfileButton()));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.text('AS'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('with no picture at all the circle is initials', (
    WidgetTester tester,
  ) async {
    answerWith(null);
    final MoneyStore s = await _store();
    await tester.pumpWidget(host(s, const ProfileButton()));
    await tester.pumpAndSettle();
    expect(find.text('AS'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the profile block draws the same picture', (
    WidgetTester tester,
  ) async {
    answerWith(_png);
    final MoneyStore s = await _store(avatar: 'key-photo');
    await tester.pumpWidget(host(s, ProfileHeaderBlock(store: s, onTap: null)));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
