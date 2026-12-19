/// Turning what the database returns into what the app's models hold.
///
/// PostgREST does not return the types Dart wants: a `numeric` can arrive as a
/// number or as a string, a `time` arrives as `HH:MM:SS`, a `date` as
/// `YYYY-MM-DD`, and an array as a `List<dynamic>`. Every one of those is a
/// place where a silent cast would put a wrong number on a screen, so they are
/// converted in one file, once.
library;

import 'format.dart';

/// A decimal column (`numeric`) as a double. Accepts a number or a string,
/// because the client can see either.
double money(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String)
    return double.tryParse(toLatinDigits(v).replaceAll(',', '')) ?? 0;
  return 0;
}

/// `HH:MM:SS` from the database as the `HH:MM` the app stores, and null when
/// there is no time.
String? clock(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  final List<String> parts = v.split(':');
  if (parts.length < 2) return v;
  return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
}

/// A `date` column as `YYYY-MM-DD`, or null.
String? day(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  return v.length >= 10 ? v.substring(0, 10) : v;
}

/// A `text[]` column as the list the app holds.
List<String> tags(dynamic v) {
  if (v is List) return <String>[for (final dynamic e in v) '$e'];
  return const <String>[];
}

/// A nullable text column: empty and null both become ''.
String text(dynamic v) => v == null ? '' : '$v';

/// A boolean column, which is null on rows written before it existed.
bool flag(dynamic v) => v == true || v == 'true' || v == 1;

/// An instant, for a `timestamptz` column.
DateTime? instant(dynamic v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;
