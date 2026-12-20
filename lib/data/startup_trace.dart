/// How long the cold path took, step by step.
///
/// A cold start is not one number, it is two halves: everything the phone does
/// before any of this app's Dart runs - the process, the activity, the engine -
/// and then what the app itself does before the first frame. The phone's half
/// is timed in Kotlin, from the moment the system created the process, and the
/// app's half is timed here on one clock.
///
/// The first table he read was wrong in a way that mattered: `runApp` showed
/// -18ms because a second mark of the same name overwrote the first and left a
/// later value sitting before an earlier one. So there is one clock now, it
/// never goes backwards, a name is recorded once, and every row is the gap
/// from the row above it.
///
/// It was on in every build, release included, while the cold path was being
/// measured - he takes release builds only, and a measurement he cannot see is
/// not a measurement. The measurement is done, so it is off.
library;

import 'package:flutter/services.dart';

/// Whether the cold path is measured at all.
///
/// Off, and it stays off: the path has been measured on his phone and he has
/// seen the numbers. Nothing is recorded while this is false - not the marks,
/// not the phone's own rows - so the table costs nothing on a launch, and the
/// code is still here for the next time a launch needs taking apart. Turn it on
/// for one build, read the table, turn it back off.
bool startupTraceVisible = false;

/// Whether to record at all.
bool get startupTracing => startupTraceVisible;

final MethodChannel _boot = const MethodChannel('moneyday/boot');

/// One clock for the whole of `main()`.
final Stopwatch _clock = Stopwatch();

/// The highest value handed out, so a row can never be earlier than the one
/// above it even if the clock is coarse.
int _last = 0;

/// The app's own rows, in milliseconds from the first line of `main()`.
final List<MapEntry<String, int>> _dart = <MapEntry<String, int>>[];

/// The phone's rows, each a duration in milliseconds, in the order they
/// happened: process to activity, activity to engine, engine to `main()`.
final List<MapEntry<String, int>> _phone = <MapEntry<String, int>>[];

/// Whether the phone's numbers arrived. Without them the table is the app's
/// half only, which is still a true measurement, just a shorter one.
bool _havePhone = false;

/// Milliseconds from the process being created to the first line of `main()`.
int _offset = 0;

/// Starts the clock. The first line of `main()` calls this, so the app's half
/// is measured from the entry point rather than from the first mark.
void startupStart() {
  if (!startupTracing) return;
  _clock.start();
}

/// One step of the cold path, in milliseconds from the first line of `main()`.
///
/// A name is recorded once: a later mark with the same name is ignored, which
/// is the bug that made `runApp` read as negative.
void startupMark(String what) {
  if (!startupTracing) return;
  if (!_clock.isRunning) _clock.start();
  int now = _clock.elapsedMilliseconds;
  if (now < _last) now = _last;
  _last = now;
  for (final MapEntry<String, int> e in _dart) {
    if (e.key == what) return;
  }
  _dart.add(MapEntry<String, int>(what, now));
}

/// Reads the phone's half: when the process started, when the activity was
/// created, when the engine was attached, and what the phone's clock reads now.
///
/// The call itself is the ruler: the reply lands `_clock.elapsedMilliseconds`
/// into `main()`, so the phone's clock at the first line of `main()` is `now`
/// minus that.
Future<Map<String, Object?>?> startupReadPhoneMarks() async {
  // The call is made whether or not the table is on: the same reply carries the
  // saved values the phone read while the engine was coming up, and a launch
  // that skipped this would go back to waiting on the preferences file before
  // the first frame. Only the recording below is switched off with the table.
  try {
    final Map<Object?, Object?>? m = await _boot
        .invokeMapMethod<Object?, Object?>('marks');
    if (m == null) return null;
    if (!startupTracing) return _prefsOf(m);
    final int start = (m['processStart'] as num?)?.toInt() ?? 0;
    final int created = (m['activityCreate'] as num?)?.toInt() ?? 0;
    final int engine = (m['engineAttached'] as num?)?.toInt() ?? 0;
    final int now = (m['now'] as num?)?.toInt() ?? 0;
    final int replyAt = _clock.elapsedMilliseconds;
    final int mainAt = now - replyAt;
    if (start <= 0 || created < start || engine < created || mainAt < engine) {
      return _prefsOf(m);
    }
    _offset = mainAt - start;
    _phone
      ..clear()
      ..add(MapEntry<String, int>('phone: launch to activity', created - start))
      ..add(MapEntry<String, int>('phone: activity to engine', engine - created))
      ..add(MapEntry<String, int>('phone: engine to main', mainAt - engine));
    _havePhone = true;
    return _prefsOf(m);
  } catch (_) {
    // No marks reads the same as no phone half: the app's rows still stand.
    return null;
  }
}

/// The saved values the phone read while the engine was coming up, in the shape
/// `MapPrefs` takes. Null when the phone did not send any, and then the launch
/// reads them the way it always did.
Map<String, Object?>? _prefsOf(Map<Object?, Object?> m) {
  final Object? raw = m['prefs'];
  if (raw is! Map) return null;
  final Map<String, Object?> out = <String, Object?>{};
  for (final MapEntry<Object?, Object?> e in raw.entries) {
    final Object? k = e.key;
    if (k is String) out[k] = e.value;
  }
  return out.isEmpty ? null : out;
}

/// Every row, as a running total from the process being created.
List<MapEntry<String, int>> _cumulative() {
  final List<MapEntry<String, int>> out = <MapEntry<String, int>>[];
  int running = 0;
  for (final MapEntry<String, int> e in _phone) {
    running += e.value;
    out.add(MapEntry<String, int>(e.key, running));
  }
  final int base = _havePhone ? _offset : 0;
  for (final MapEntry<String, int> e in _dart) {
    int v = base + e.value;
    if (v < running) v = running;
    running = v;
    out.add(MapEntry<String, int>(e.key, v));
  }
  return out;
}

/// The marks so far, in the order they happened.
Map<String, int> get startupMarks {
  final Map<String, int> out = <String, int>{};
  for (final MapEntry<String, int> e in _cumulative()) {
    out[e.key] = e.value;
  }
  return Map<String, int>.unmodifiable(out);
}

/// The total, from the process being created to the last mark.
int get startupTotal {
  final List<MapEntry<String, int>> rows = _cumulative();
  return rows.isEmpty ? 0 : rows.last.value;
}

/// The gap between one mark and the one before it. Never negative.
List<MapEntry<String, int>> get startupSteps {
  final List<MapEntry<String, int>> out = <MapEntry<String, int>>[];
  int previous = 0;
  for (final MapEntry<String, int> e in _cumulative()) {
    out.add(MapEntry<String, int>(e.key, e.value - previous));
    previous = e.value;
  }
  return out;
}
