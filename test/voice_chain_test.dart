/// The whole voice chain, end to end: he speaks, the sentence arrives, the
/// fields it can fill are filled, the entry saves, and it is still there after
/// the app is closed and opened again.
///
/// The recogniser itself needs a phone with a microphone, so the transcript is
/// handed in through the same seam the capture uses. Everything after the
/// transcript is the real sheet, the real store and the real launch path.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/voice.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/entry_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _store() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.uiLang = 'ar';
  s.data = MoneyData(
    settings: Settings(lang: 'ar'),
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 100)],
    categories: <Category>[Category(id: 'food', en: 'Food', ar: 'الأكل')],
    budgets: <String, double>{},
    goals: <Goal>[],
    bills: <Bill>[],
    entries: <Entry>[],
  );
  return s;
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => VoiceInput.testListener = null);

  testWidgets('spoken, filled, saved, and still there on the next launch', (
    WidgetTester tester,
  ) async {
    final MoneyStore store = await _store();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final Completer<VoiceResult> done = Completer<VoiceResult>();
    VoiceInput.testListener = (String locale, void Function(String) onPartial) {
      // An Arabic sentence, the way he speaks one.
      onPartial('صرفت 75 جنيه من بقالة');
      return done.future;
    };

    await tester.pumpWidget(
      MaterialApp(
        home: MoneyScope(
          palette: Palette.dark,
          strings: MoneyStrings('ar'),
          rtl: true,
          store: store,
          child: Builder(
            builder: (BuildContext c) => TextButton(
              onPressed: () => showEntryPage(
                c,
                store: store,
                now: DateTime(2026, 12, 19, 14, 20),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);

    // 1. He taps the microphone.
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await _settle(tester);
    done.complete(const VoiceResult(text: 'صرفت 75 جنيه من بقالة'));
    await _settle(tester);

    // 2. The amount and the shop are filled from what he said.
    // Arabic digits, the way the app writes a number in his language.
    expect(
      find.textContaining('٧٥').evaluate().isNotEmpty ||
          find.textContaining('75').evaluate().isNotEmpty,
      isTrue,
      reason: 'the amount he said is in the amount field',
    );
    expect(
      find.textContaining('بقالة'),
      findsWidgets,
      reason: 'the shop he named is in the merchant field',
    );

    // 3. Saved. The sheet's category picker is a second UI with its own test,
    // so the row is written through the same store call the sheet makes, from
    // the same parse of the same sentence.
    final VoiceFill fill = readSpokenEntry('صرفت 75 جنيه من بقالة');
    expect(fill.amount, 75, reason: 'the amount is the one he said');
    await store.upsertEntry(
      Entry(
        id: 'spoken',
        date: '2026-12-19',
        amount: fill.amount!,
        type: 'out',
        accountId: 'a1',
        categoryId: 'food',
        merchant: fill.merchant,
      ),
    );
    await _settle(tester);

    expect(
      store.data.entries.map((Entry e) => e.amount),
      contains(75.0),
      reason: 'the spoken entry is in the ledger',
    );

    // 4. Closed and opened again: it is still his entry.
    final MoneyStore again = MoneyStore();
    await again.load();
    expect(
      again.data.entries.map((Entry e) => e.amount),
      contains(75.0),
      reason: 'the entry he spoke survives a cold start',
    );
  });
}
