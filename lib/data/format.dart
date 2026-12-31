import 'period.dart';

/// Arabic-Indic digits, in one place.
///
/// The Arabic interface prints ٠١٢٣ and the English one prints 0123. It is a
/// shape, never a value: the stored rows, the sync and the backup all keep plain
/// numbers, and everything that reads a number parses Latin digits.
///
/// The switch is here rather than passed through eighty-six call sites, so a
/// screen cannot print one number in one alphabet and the next in the other.
/// [MoneyStore] sets it from the language, and it defaults to off, which is what
/// the tests and the English build see.
bool kArabicNumerals = false;

/// Sets the digit shape from the interface language.
void setNumeralsForLanguage(String lang) {
  kArabicNumerals = lang == 'ar';
}

/// Latin digits to Arabic-Indic when the Arabic interface is on. Anything that
/// is not a digit is left exactly as it is.
String localizeDigits(String s) {
  if (!kArabicNumerals || s.isEmpty) return s;
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final int c = s.codeUnitAt(i);
    if (c >= 0x30 && c <= 0x39) {
      out.writeCharCode(0x0660 + (c - 0x30));
    } else {
      out.write(s[i]);
    }
  }
  return out.toString();
}

/// A plain count, percentage or size for display: Latin digits in the English
/// UI, Arabic-Indic in the Arabic one. Stored values never go through this.
String formatCount(num v) {
  final bool whole = v == v.roundToDouble();
  return localizeDigits(whole ? v.round().toString() : v.toString());
}

/// Arabic-Indic back to Latin, for anything that reads a number a person typed
/// or pasted: a keyboard may give ٥ and the parser must still see 5. The Arabic
/// thousands and decimal marks come back as , and . for the same reason.
String toLatinDigits(String s) {
  if (s.isEmpty) return s;
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final int c = s.codeUnitAt(i);
    if (c >= 0x0660 && c <= 0x0669) {
      out.writeCharCode(0x30 + (c - 0x0660));
    } else if (c >= 0x06F0 && c <= 0x06F9) {
      out.writeCharCode(0x30 + (c - 0x06F0));
    } else if (c == 0x066C) {
      out.write(',');
    } else if (c == 0x066B) {
      out.write('.');
    } else {
      out.write(s[i]);
    }
  }
  return out.toString();
}

/// Every figure on screen is drawn through [formatMoney]. While the privacy
/// toggle is on, the figure is replaced by [kMaskedFigure]: the numbers leave
/// the screen and the layout does not move. Percentages, dates and progress
/// bars are not money and stay.
///
/// Anything that has to *use* a number rather than show it - an editable field,
/// a PDF, a spreadsheet - calls [formatMoneyRaw], so a hidden screen can never
/// hand a mask to something that will act on it.
bool kFiguresHidden = false;
const String kMaskedFigure = '••••';

String formatMoney(num value, {bool signed = false}) =>
    kFiguresHidden ? kMaskedFigure : formatMoneyRaw(value, signed: signed);

/// Number formatting for money, matching the web app's plain thousands
/// grouping with tabular figures (no currency symbol: the app prints the
/// currency code separately, in a smaller span). Never masked.
String formatMoneyRaw(num value, {bool signed = false}) {
  // Rounding happens on the decimal digits, not on the binary value. Adding
  // doubles lands a hair above or below the true number - a hundred 0.07 rows
  // come to 7.000000000000001, and 2.675 is stored as 2.67499999999999982 -
  // and rounding the binary value prints 7.00 where it should print 7, and
  // 2.67 where money rounds to 2.68.
  final bool neg = value < 0;
  final String six = value.abs().toDouble().toStringAsFixed(6);
  final int dot = six.indexOf('.');
  final String wholeStr = six.substring(0, dot);
  final String frac = six.substring(dot + 1);
  int cents = int.parse(wholeStr) * 100 + int.parse(frac.substring(0, 2));
  if (frac.length > 2 && int.parse(frac[2]) >= 5) cents += 1;
  final String digits = (cents ~/ 100).toString();
  final int fracPart = cents % 100;
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  final String body = fracPart == 0
      ? out.toString()
      : '$out.${fracPart.toString().padLeft(2, '0')}';
  if (neg && cents != 0) return localizeDigits('-$body');
  if (signed && cents != 0) return localizeDigits('+$body');
  return localizeDigits(body);
}

/// A figure that stands on its own - a day's total above its rows - written
/// the way those rows are written: a sign, the amount, then the currency.
/// Zero carries no sign: a day that only moved money between his own accounts
/// is neither a gain nor a loss. Masked with everything else when the figures
/// are hidden.
String formatSignedTotal(double value, String currency, bool ar) {
  final String label = currencyLabel(currency, ar);
  // A hidden screen hides the sign too. A "+" beside a mask still tells the
  // eye the day came out ahead, which is the one thing the toggle exists to
  // take off the screen; the rows under it are a bare mask, and so is this.
  if (kFiguresHidden) return '${formatMoney(0)} $label';
  final String body = formatMoney(value.abs());
  final String sign = value > 0.004 ? '+' : (value < -0.004 ? '-' : '');
  return '$sign$body $label';
}

const List<String> kMonthNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> kMonthNamesAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String monthLabel(String ym, {required bool ar}) {
  final List<String> parts = ym.split('-');
  if (parts.length < 2) return ym;
  final int m = int.tryParse(parts[1]) ?? 1;
  final int y = int.tryParse(parts[0]) ?? 2026;
  final String name = (ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
  return localizeDigits('$name $y');
}

/// The stretch of days the header names. Day 1 is the calendar month, so the
/// label stays the month's name; any other start day shows the period itself,
/// "25 Nov - 24 Jan", which is also what the month-start row shows, so the two
/// read as one thing.
String periodLabel(String month, int startDay, {required bool ar}) {
  if (clampStartDay(startDay) == 1) return monthLabel(month, ar: ar);
  String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final DateTime start = periodStartOf(month, startDay);
  final DateTime end = periodEndOf(month, startDay);
  // The year is named on both ends only when the period crosses one, which is
  // the rule the Analysis screen has always used: "25 Dec 2026 - 24 Jan 2027"
  // for a cycle that runs into the next year, "25 Nov - 24 Dec" for one that
  // does not. He asked for one period, written one way, everywhere.
  final bool sameYear = start.year == end.year;
  String one(DateTime t) {
    final String day = shortDate(ymd(t), ar: ar);
    if (sameYear) return day;
    return '$day ${ar ? localizeDigits('${t.year}') : t.year}';
  }
  return '${one(start)} - ${one(end)}';
}

/// Weekday names, short, exactly as the served bundle carries them
/// (`km` in the app: Egyptian Arabic, not the MSA forms).
const List<String> kWeekdaysEn = <String>[
  'Sun',
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
];
const List<String> kWeekdaysAr = <String>[
  'الأحد',
  'الاتنين',
  'التلات',
  'الأربع',
  'الخميس',
  'الجمعة',
  'السبت',
];

/// A date key as `yyyy-MM-dd`. Entries written by the web app can arrive as
/// `yyyyMMdd`, and a header that printed those raw is a date that is not a date.
String isoFromKey(String key) {
  final String k = key.replaceAll('-', '');
  if (k.length != 8) return key;
  return '${k.substring(0, 4)}-${k.substring(4, 6)}-${k.substring(6, 8)}';
}

/// "14:20" in the reader's digits, and "2:20 م" in Arabic. The value stored is
/// the same 24-hour string; only what is printed changes.
String formatTime(String hhmm, {required bool ar}) {
  final List<String> p = hhmm.split(':');
  if (p.length < 2) return localizeDigits(hhmm);
  final int h = int.tryParse(p[0]) ?? 0;
  final String mm = p[1].padLeft(2, '0');
  if (!ar) return localizeDigits('$h:$mm');
  final String suffix = h < 12 ? 'ص' : 'م';
  final int h12 = h % 12 == 0 ? 12 : h % 12;
  return localizeDigits('$h12:$mm $suffix');
}

/// "18 Dec" / "18 ديسمبر" for a `yyyy-MM-dd` date.
String shortDate(String raw, {required bool ar}) {
  final String ymd = isoFromKey(raw);
  final List<String> p = ymd.split('-');
  if (p.length < 3) return ymd;
  final int m = int.tryParse(p[1]) ?? 1;
  final int d = int.tryParse(p[2]) ?? 1;
  final String name = (ar ? kMonthNamesAr : kMonthNames)[(m - 1).clamp(0, 11)];
  return localizeDigits(ar ? '$d $name' : '$d ${name.substring(0, 3)}');
}

/// The currencies the app offers, with the Arabic name where one is needed.
/// Not the whole ISO list: the ones he is likely to hold, and the major ones.
const List<String> kCurrencies = <String>[
  'EGP',
  'USD',
  'EUR',
  'GBP',
  'SAR',
  'AED',
  'KWD',
  'QAR',
  'BHD',
  'OMR',
  'JOD',
  'MAD',
  'TND',
  'DZD',
  'LYB',
  'SDG',
  'TRY',
  'INR',
  'CAD',
  'AUD',
  'JPY',
  'CNY',
  'CHF',
  'SEK',
];

/// The currency's label next to an amount: the Arabic pound sign for EGP in
/// Arabic, the code otherwise, because an unfamiliar symbol is worse than a
/// code he can read.
String currencyLabel(String code, bool ar) {
  if (code == 'EGP') return ar ? 'ج.م' : 'EGP';
  return code;
}

/// A currency as it is said inside a sentence, in the reader's own language.
///
/// [currencyLabel] is what follows a figure - "200 USD" - and a code there is
/// what a man expects. Inside a sentence it is not: "plus 100 USD" in the middle
/// of an Arabic line is an English fragment in an Arabic sentence. This is the
/// word, and the order of the sentence is the caller's business.
String currencyWord(String code, bool ar) {
  if (!ar) return code;
  switch (code) {
    case 'EGP':
      return 'جنيه';
    case 'USD':
      return 'دولار';
    case 'EUR':
      return 'يورو';
    case 'GBP':
      return 'جنيه إسترليني';
    case 'SAR':
      return 'ريال';
    case 'AED':
      return 'درهم';
    case 'KWD':
      return 'دينار كويتي';
    case 'QAR':
      return 'ريال قطري';
    default:
      return code;
  }
}

/// Countries the app offers, with the currency each one defaults to. A country
/// pick only sets the default; the currency is its own setting.
const Map<String, String> kCountryCurrency = <String, String>{
  'EG': 'EGP',
  'SA': 'SAR',
  'AE': 'AED',
  'KW': 'KWD',
  'QA': 'QAR',
  'BH': 'BHD',
  'OM': 'OMR',
  'JO': 'JOD',
  'MA': 'MAD',
  'TN': 'TND',
  'DZ': 'DZD',
  'LY': 'LYB',
  'SD': 'SDG',
  'TR': 'TRY',
  'GB': 'GBP',
  'US': 'USD',
  'CA': 'CAD',
  'AU': 'AUD',
  'DE': 'EUR',
  'FR': 'EUR',
  'IN': 'INR',
  'JP': 'JPY',
  'CN': 'CNY',
  'CH': 'CHF',
};

/// The country's name for a picker, in the app's language.
String countryName(String code, bool ar) {
  const Map<String, List<String>> names = <String, List<String>>{
    'EG': <String>['Egypt', 'مصر'],
    'SA': <String>['Saudi Arabia', 'السعودية'],
    'AE': <String>['United Arab Emirates', 'الإمارات'],
    'KW': <String>['Kuwait', 'الكويت'],
    'QA': <String>['Qatar', 'قطر'],
    'BH': <String>['Bahrain', 'البحرين'],
    'OM': <String>['Oman', 'عمان'],
    'JO': <String>['Jordan', 'الأردن'],
    'MA': <String>['Morocco', 'المغرب'],
    'TN': <String>['Tunisia', 'تونس'],
    'DZ': <String>['Algeria', 'الجزائر'],
    'LY': <String>['Libya', 'ليبيا'],
    'SD': <String>['Sudan', 'السودان'],
    'TR': <String>['Turkey', 'تركيا'],
    'GB': <String>['United Kingdom', 'بريطانيا'],
    'US': <String>['United States', 'أمريكا'],
    'CA': <String>['Canada', 'كندا'],
    'AU': <String>['Australia', 'أستراليا'],
    'DE': <String>['Germany', 'ألمانيا'],
    'FR': <String>['France', 'فرنسا'],
    'IN': <String>['India', 'الهند'],
    'JP': <String>['Japan', 'اليابان'],
    'CN': <String>['China', 'الصين'],
    'CH': <String>['Switzerland', 'سويسرا'],
  };
  final List<String>? pair = names[code];
  if (pair == null) return code;
  return ar ? pair[1] : pair[0];
}
