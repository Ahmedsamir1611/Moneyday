/// The startup table has to be readable as a timeline.
///
/// The first one he was sent was not: `runApp` showed -18ms, because a second
/// mark of the same name overwrote the first and left a later value sitting
/// before an earlier one. A negative step is not a slow step, it is a broken
/// ruler - and a broken ruler sends the next fix to the wrong place.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/startup_trace.dart';

void main() {
  test('every step is the gap from the one above, and none is negative', () {
    startupStart();
    startupMark('engine ready');
    startupMark('settings read');
    // The same name twice: the second one must not move the first.
    startupMark('settings read');
    startupMark('ledger loaded');
    startupMark('first frame');

    final List<MapEntry<String, int>> steps = startupSteps;
    expect(steps.map((MapEntry<String, int> e) => e.key).toList(), <String>[
      'engine ready',
      'settings read',
      'ledger loaded',
      'first frame',
    ]);
    for (final MapEntry<String, int> step in steps) {
      expect(
        step.value,
        greaterThanOrEqualTo(0),
        reason: '${step.key} went backwards',
      );
    }
    // And the running total is the last row, not the sum of a map that was
    // rewritten underneath it.
    expect(startupTotal, greaterThanOrEqualTo(0));
    expect(startupMarks.length, steps.length);
  });

  test('a mark can never be earlier than the row above it', () {
    startupStart();
    startupMark('a');
    startupMark('b');
    final List<MapEntry<String, int>> steps = startupSteps;
    int running = 0;
    for (final MapEntry<String, int> step in steps) {
      running += step.value;
      expect(running, greaterThanOrEqualTo(0));
    }
  });
}
