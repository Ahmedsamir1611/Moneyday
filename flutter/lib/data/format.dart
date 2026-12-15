/// Number formatting for money, matching the web app's plain thousands
/// grouping with tabular figures (no currency symbol: the app prints the
/// currency code separately, in a smaller span).
String formatMoney(num value, {bool signed = false}) {
  final num abs = value.abs();
  final bool whole = abs == abs.roundToDouble();
  final String digits = whole
      ? abs.round().toString()
      : abs.toStringAsFixed(2);
  final int dot = digits.indexOf('.');
  final String intPart = dot == -1 ? digits : digits.substring(0, dot);
  final String frac = dot == -1 ? '' : digits.substring(dot);
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) out.write(',');
    out.write(intPart[i]);
  }
  final String body = '$out$frac';
  if (value < 0) return '-$body';
  if (signed) return '+$body';
  return body;
}

const List<String> kMonthNames = <String>[
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

const List<String> kMonthNamesAr = <String>[
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String monthLabel(String ym, {required bool ar}) {
  final List<String> parts = ym.split('-');
  if (parts.length < 2) return ym;
  final int m = int.tryParse(parts[1]) ?? 1;
  final int y = int.tryParse(parts[0]) ?? 2026;
  final String name = (ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
  return '$name $y';
}

/// Weekday names, short, exactly as the served bundle carries them
/// (`km` in the app: Egyptian Arabic, not the MSA forms).
const List<String> kWeekdaysEn = <String>['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const List<String> kWeekdaysAr = <String>['الأحد', 'الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت'];

/// "18 Dec" / "18 ديسمبر" for a `yyyy-MM-dd` date.
String shortDate(String ymd, {required bool ar}) {
  final List<String> p = ymd.split('-');
  if (p.length < 3) return ymd;
  final int m = int.tryParse(p[1]) ?? 1;
  final int d = int.tryParse(p[2]) ?? 1;
  final String name = (ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
  return ar ? '$d $name' : '$d ${name.substring(0, 3)}';
}
