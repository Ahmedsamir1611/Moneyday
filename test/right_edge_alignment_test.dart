/// Every horizontal element on Home has to close on one right edge.
///
/// The where-it-went track reserved 78 points for a floating button that is not
/// in that band, the day strip was a fixed-cell list that stopped short and
/// dropped its seventh day, and the budget tracks stopped at their share
/// column. On a 364-point phone the four of them ended 78, 96, 84 and 44 points
/// short of the card's inner edge, so the page read as ragged down its right
/// side. This pins all four to that edge at 364 and at 390.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/design/components.dart';
import 'package:moneyday/design/theme.dart';
import 'package:moneyday/design/tokens.dart';
import 'package:moneyday/i18n/strings.dart';
import 'package:moneyday/screens/home_screen_b.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double _tolerance = 0.5;

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

MoneyData _data(DateTime now) {
  final String month =
      '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}';
  return MoneyData(
    settings: Settings(monthStart: 1),
    month: month,
    accounts: <Account>[Account(id: 'a1', name: 'Cash', opening: 9000)],
    categories: <Category>[
      Category(id: 'food', en: 'Food', ar: 'الأكل'),
      Category(id: 'home', en: 'Home', ar: 'البيت'),
    ],
    budgets: <String, double>{'food': 2000, 'home': 4000},
    goals: <Goal>[],
    bills: <Bill>[Bill(id: 'b1', name: 'Internet', amount: 300, day: now.day)],
    entries: <Entry>[
      Entry(
        id: '1',
        date: _ymd(now),
        amount: 800,
        type: 'out',
        categoryId: 'food',
        accountId: 'a1',
        month: month,
      ),
      Entry(
        id: '2',
        date: _ymd(now),
        amount: 600,
        type: 'out',
        categoryId: 'home',
        accountId: 'a1',
        month: month,
      ),
    ],
  );
}

Future<MoneyStore> _store(MoneyData data) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data = data;
  return s;
}

/// A tall viewport so the whole page is laid out in one pass. Only the width
/// matters here, and it is the one his phone reports.
Future<void> _pumpAt(WidgetTester tester, MoneyStore store, double width) async {
  tester.view.physicalSize = Size(width, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MoneyScope(
        palette: Palette.light,
        strings: MoneyStrings('en'),
        rtl: false,
        store: store,
        child: Scaffold(
          body: HomeScreenB(
            store: store,
            onOpenActivity: () {},
            onSelectTab: (int i) {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final double width in <double>[364, 390]) {
    testWidgets('every track on Home closes on the card edge at $width', (
      WidgetTester tester,
    ) async {
      final DateTime now = DateTime.now();
      final MoneyStore store = await _store(_data(now));
      await _pumpAt(tester, store, width);

      // The card's inner right edge: the page inset on both sides.
      final double edge = width - Space.page;

      // 1. Where it went: the track and the rows under it end together.
      final Rect whereTrack = tester.getRect(
        find.byKey(const ValueKey<String>('where-track')),
      );
      expect(
        whereTrack.right,
        closeTo(edge, _tolerance),
        reason: 'the where-it-went track stops short of the card edge',
      );
      final Rect whereRow = tester.getRect(
        find.byType(CategoryShareRow).first,
      );
      expect(
        whereTrack.right,
        closeTo(whereRow.right, _tolerance),
        reason: 'the track does not end on its own row edge',
      );

      // 2. The bills day strip: seven days, ending on that same edge.
      final Rect strip = tester.getRect(
        find.byKey(const ValueKey<String>('bills-day-strip')),
      );
      expect(
        strip.right,
        closeTo(edge, _tolerance),
        reason: 'the day strip stops short of the card edge',
      );
      // The last of the seven cells is the thing that actually has to reach
      // it: the strip's own box took the full width even when its cells did
      // not.
      final Rect lastCell = tester.getRect(
        find.byKey(const ValueKey<String>('day-cell-6')),
      );
      expect(
        lastCell.right,
        closeTo(edge, _tolerance),
        reason: 'the seventh day does not reach the card edge',
      );
      expect(
        find.byKey(const ValueKey<String>('day-cell-7')),
        findsNothing,
        reason: 'the strip carries a week, not eight days',
      );

      // 3. The Bills link in that section's header: the whole link, chevron
      // included, since the chevron is the last thing on that line.
      final Rect billsLink = tester.getRect(
        find
            .ancestor(
              of: find.text('Bills'),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      expect(
        billsLink.right,
        closeTo(edge, _tolerance),
        reason: 'the Bills link stops short of the card edge',
      );

      // 4. Budget rows: the share and the track both close on the row edge.
      for (int i = 0; i < 2; i++) {
        final Rect track = tester.getRect(
          find.byKey(ValueKey<String>('budget-track-$i')),
        );
        expect(
          track.right,
          closeTo(edge, _tolerance),
          reason: 'budget track $i stops short of the row edge',
        );
        final Rect share = tester.getRect(
          find.byKey(ValueKey<String>('budget-share-$i')),
        );
        expect(
          share.right,
          closeTo(edge, _tolerance),
          reason: 'budget share $i does not close on the row edge',
        );
        expect(
          track.right,
          closeTo(share.right, _tolerance),
          reason: 'budget track $i and its share end on different edges',
        );
      }
    });
  }

  testWidgets('the day strip shows seven days', (WidgetTester tester) async {
    final DateTime now = DateTime.now();
    final MoneyStore store = await _store(_data(now));
    await _pumpAt(tester, store, 364);
    final Rect stripRect = tester.getRect(
      find.byKey(const ValueKey<String>('bills-day-strip')),
    );
    // Seven cells, one per day, sharing the width equally: the fixed 40-point
    // cells dropped the seventh day and left a gap at the end.
    for (int i = 0; i < 7; i++) {
      final Rect cell = tester.getRect(
        find.byKey(ValueKey<String>('day-cell-$i')),
      );
      expect(
        cell.width,
        closeTo(stripRect.width / 7, 0.5),
        reason: 'day cell $i is not a seventh of the strip',
      );
    }
  });
}
