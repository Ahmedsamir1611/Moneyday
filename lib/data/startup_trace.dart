/// How long the cold path took, step by step.
///
/// Five seconds to open the app is a number that has to be taken apart before
/// anything can be fixed: the process, the engine, the saved settings, the
/// ledger, the first frame, the lock. Each step records itself here, and a
/// debug build shows the table in Settings - on his own phone, without a cable
/// and without logcat.
///
/// A release build records nothing and shows nothing: the map is empty unless
/// the build asked for it.
library;

/// The startup table is on in every build for now, release included: he takes
/// release builds only, and a measurement he cannot see is not a measurement.
/// It comes out again once the cold path has been measured on his phone.
const bool kStartupTraceVisible = true;

/// Whether to record at all.
bool get startupTracing => kStartupTraceVisible;

final Map<String, int> _marks = <String, int>{};
final Stopwatch _clock = Stopwatch()..start();

/// One step of the cold path, in milliseconds from the start of `main()`.
void startupMark(String what) {
  if (!startupTracing) return;
  _marks[what] = _clock.elapsedMilliseconds;
}

/// The marks so far, in the order they happened.
Map<String, int> get startupMarks => Map<String, int>.unmodifiable(_marks);

/// The total, from `main()` to the last mark.
int get startupTotal => _marks.isEmpty ? 0 : _marks.values.last;

/// The gap between one mark and the one before it.
List<MapEntry<String, int>> get startupSteps {
  final List<MapEntry<String, int>> out = <MapEntry<String, int>>[];
  int previous = 0;
  for (final MapEntry<String, int> e in _marks.entries) {
    out.add(MapEntry<String, int>(e.key, e.value - previous));
    previous = e.value;
  }
  return out;
}
