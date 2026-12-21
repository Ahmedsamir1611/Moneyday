/// Reading a spoken sentence into every field of an entry.
///
/// This is the web app's own reader, ported rather than reinvented. The Flutter
/// version that replaced it filled the description and left the amount empty,
/// because it only trusted a figure that sat next to a currency word or a money
/// verb: "قبضت مرتب" and "spinneys two fifty" both came back with no amount.
/// The web version read Arabic number words, both languages at once, and gave
/// back an amount, a type, a category and an account. That is what this file is.
///
/// Nothing here knows which language the app is in. The sentence decides: the
/// same tables answer "خمسة وسبعين جنيه من بقالة" and "seventy five pounds at
/// the supermarket", in one pass, whatever the screen is set to.
library;

/// What one spoken sentence gave an entry.
class SpokenEntry {
  const SpokenEntry({
    this.amount,
    this.type = 'out',
    this.categoryId = '',
    this.accountId = '',
    this.note = '',
    this.date,
    this.transfer = false,
    this.ambiguous = false,
    this.candidates = const <double>[],
  });

  /// The figure it heard, or null when the sentence carried none.
  final double? amount;

  /// 'in' when the sentence says the money came in, 'out' otherwise.
  final String type;

  /// A category id from the app's own tree, or empty when nothing matched.
  final String categoryId;

  /// The account the sentence named, or empty. Never guessed: a sentence that
  /// names no account is his to pick.
  final String accountId;

  /// The whole sentence, trimmed, as the row's description.
  final String note;

  final DateTime? date;

  /// The sentence names a move between accounts.
  final bool transfer;

  /// More than one figure with nothing to choose between them. The first is
  /// used and the screen can say so rather than pretend it was certain.
  final bool ambiguous;
  final List<double> candidates;

  bool get anything => amount != null || categoryId.isNotEmpty || accountId.isNotEmpty;
}

const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const String _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

/// One spelling for both languages: digits to Latin, the letters that are
/// written more than one way folded together, no diacritics, one case.
String spokenNorm(String input) {
  final StringBuffer b = StringBuffer();
  for (final int rune in input.runes) {
    final String ch = String.fromCharCode(rune);
    final int a = _arabicDigits.indexOf(ch);
    final int p = _persianDigits.indexOf(ch);
    if (a >= 0) {
      b.write(a);
    } else if (p >= 0) {
      b.write(p);
    } else if (ch == '\u066B') {
      b.write('.');
    } else if (ch == '\u066C' || ch == '\u060C') {
      b.write(',');
    } else if (ch == '\u0640') {
      // tatweel: a stretched letter, not a letter of its own
    } else if (rune >= 0x064B && rune <= 0x065F) {
      // harakat
    } else if (ch == '\u0670') {
      // superscript alef
    } else if (ch == 'أ' || ch == 'إ' || ch == 'آ') {
      b.write('ا');
    } else if (ch == 'ى') {
      b.write('ي');
    } else if (ch == 'ة') {
      b.write('ه');
    } else if (ch == 'ؤ') {
      b.write('و');
    } else if (ch == 'ئ') {
      b.write('ي');
    } else {
      b.write(ch);
    }
  }
  return b
      .toString()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

// The number words, spelled as the fold above leaves them.
const Map<String, int> _units = <String, int>{
  'واحد': 1, 'واحده': 1, 'اتنين': 2, 'اثنين': 2, 'اتنان': 2, 'تلاته': 3,
  'ثلاثه': 3, 'تلات': 3, 'ثلاث': 3, 'اربعه': 4, 'اربع': 4, 'خمسه': 5,
  'خمس': 5, 'سته': 6, 'ست': 6, 'سبعه': 7, 'سبع': 7, 'تمانيه': 8,
  'ثمانيه': 8, 'تمن': 8, 'ثمان': 8, 'تسعه': 9, 'تسع': 9, 'عشره': 10,
  'عشر': 10, 'احداشر': 11, 'حداشر': 11, 'اتناشر': 12, 'اثناعشر': 12,
  'تلتاشر': 13, 'تلطاشر': 13, 'اربعتاشر': 14, 'خمستاشر': 15, 'ستاشر': 16,
  'سبعتاشر': 17, 'تمنتاشر': 18, 'تسعتاشر': 19,
};

const Map<String, int> _tens = <String, int>{
  'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40, 'خمسين': 50,
  'ستين': 60, 'سبعين': 70, 'تمانين': 80, 'ثمانين': 80, 'تسعين': 90,
};

const Map<String, int> _hundreds = <String, int>{
  'ميه': 100, 'مايه': 100, 'مئه': 100, 'ماءه': 100, 'مائه': 100, 'ميت': 100,
  'تلتميت': 300, 'تلاتميت': 300, 'ربعميت': 400, 'خمسميت': 500, 'ستميت': 600,
  'سبعميت': 700, 'تمنميت': 800, 'تسعميت': 900, 'ميتين': 200, 'مئتين': 200,
  'مائتين': 200, 'ميتان': 200, 'تلتميه': 300, 'تلاتميه': 300, 'ثلاثميه': 300,
  'ثلاثمائه': 300, 'تلتمايه': 300, 'ربعميه': 400, 'اربعميه': 400,
  'اربعمائه': 400, 'خمسميه': 500, 'خمسمائه': 500, 'خمسمايه': 500,
  'ستميه': 600, 'ستمائه': 600, 'سبعميه': 700, 'سبعمائه': 700, 'تمنميه': 800,
  'ثمانميه': 800, 'ثمانمائه': 800, 'تسعميه': 900, 'تسعمائه': 900,
};

const Map<String, int> _thousands = <String, int>{
  'الف': 1000, 'الفين': 2000, 'الاف': 1000, 'تلاف': 1000,
};

const Map<String, int> _englishUnits = <String, int>{
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6,
  'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12,
  'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'sixteen': 16,
  'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
};

const Map<String, int> _englishTens = <String, int>{
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60,
  'seventy': 70, 'eighty': 80, 'ninety': 90,
};

class _NumAt {
  const _NumAt(this.value, this.from, this.to);
  final double value;
  final int from;
  final int to;
}

bool _isNumberWord(String w) =>
    _units.containsKey(w) ||
    _tens.containsKey(w) ||
    _hundreds.containsKey(w) ||
    _thousands.containsKey(w) ||
    _englishUnits.containsKey(w) ||
    _englishTens.containsKey(w);

/// "وخمسين" and "بخمسين": the sentence runs its words together with a prefix
/// the tables do not carry.
String _stripPrefix(String w) {
  if (_isNumberWord(w)) return w;
  if (w.length > 2 && (w[0] == 'و' || w[0] == 'ب')) {
    final String rest = w.substring(1);
    if (_isNumberWord(rest)) return rest;
    if (w[0] == 'و' &&
        rest.length > 1 &&
        rest[0] == 'ب' &&
        _isNumberWord(rest.substring(1))) {
      return rest.substring(1);
    }
  }
  return w;
}

/// The number that starts at token [i], built the way a person says it:
/// "مية وخمسين" is 150, "الفين" is 2000, "twenty five" is 25.
_NumAt? _numberAt(List<String> tk, int i) {
  double cur = 0;
  double grp = 0;
  int used = i;
  int lastScale = 0;
  bool any = false;
  int j = i;
  for (; j < tk.length; j++) {
    final String w = tk[j];
    if (RegExp(r'^\d+(\.\d+)?$').hasMatch(w)) {
      if (any) break;
      return _NumAt(double.parse(w), i, j + 1);
    }
    final String wl = _stripPrefix(w);
    if (w == 'و' && any) continue;
    if (_hundreds.containsKey(wl)) {
      grp += _hundreds[wl]!;
      any = true;
      lastScale = 100;
      used = j;
      continue;
    }
    if (_thousands.containsKey(wl)) {
      final int m = _thousands[wl]!;
      if (m == 1000 && !(wl == 'الف' && grp == 0)) {
        grp = (grp == 0 ? 1.0 : grp) * 1000;
      } else if (m == 2000) {
        grp += 2000;
      } else {
        grp = (grp == 0 ? 1.0 : grp) * 1000;
      }
      cur += grp;
      grp = 0;
      any = true;
      lastScale = 1000;
      used = j;
      continue;
    }
    if (_tens.containsKey(wl)) {
      grp += _tens[wl]!;
      any = true;
      lastScale = 10;
      used = j;
      continue;
    }
    if (_units.containsKey(wl)) {
      grp += _units[wl]!;
      any = true;
      lastScale = 1;
      used = j;
      continue;
    }
    if (_englishUnits.containsKey(wl)) {
      grp += _englishUnits[wl]!;
      any = true;
      lastScale = 1;
      used = j;
      continue;
    }
    if (_englishTens.containsKey(wl)) {
      grp += _englishTens[wl]!;
      any = true;
      lastScale = 10;
      used = j;
      continue;
    }
    if (wl == 'hundred' && any) {
      grp = (grp == 0 ? 1.0 : grp) * 100;
      lastScale = 100;
      used = j;
      continue;
    }
    if (wl == 'thousand' && any) {
      cur += (grp == 0 ? 1.0 : grp) * 1000;
      grp = 0;
      lastScale = 1000;
      used = j;
      continue;
    }
    if (wl == 'and' && any) continue;
    if ((wl == 'نص' || wl == 'نصف' || wl == 'ربع') &&
        !any &&
        j + 1 < tk.length &&
        (tk[j + 1] == 'الف' || tk[j + 1] == 'ألف')) {
      cur += wl == 'ربع' ? 250 : 500;
      any = true;
      lastScale = 1000;
      j++;
      used = j;
      continue;
    }
    if (wl == 'نص' || wl == 'نصف' || wl == 'half') {
      if (any) {
        grp += lastScale >= 100 ? lastScale / 2 : 0.5;
        used = j;
        lastScale = 0;
        continue;
      }
      break;
    }
    if (wl == 'ربع' || wl == 'quarter') {
      if (any) {
        grp += lastScale >= 100 ? lastScale / 4 : 0.25;
        used = j;
        lastScale = 0;
        continue;
      }
      break;
    }
    break;
  }
  if (!any) return null;
  return _NumAt(cur + grp, i, used + 1);
}

class _Amt {
  const _Amt(this.value, this.from, this.to, this.ambiguous, this.all);
  final double value;
  final int from;
  final int to;
  final bool ambiguous;
  final List<double> all;
}

final RegExp _currencyWord = RegExp(
  r'^(جنيه|جنيها|جنية|ج|جم|egp|le|l\.e|pound|pounds|بوند)$',
);
final RegExp _currencyBefore = RegExp(r'^(egp|le|جنيه)$');
final RegExp _countWord = RegExp(
  r'^(اشخاص|شخص|حاجات|حاجه|مرات|مره|قطع|قطعه|كيلو|لتر|ساعات|ساعه|ايام|يوم|اسبوع|اشهر|شهور|persons|people|items|times|kg|liters|hours|days)$',
);

/// The money figure in a sentence, and whether it was the only one.
_Amt? _findAmount(String n) {
  final List<String> tk = n
      .replaceAll(RegExp(r'(\d),(\d{3})(?!\d)'), r'$1$2')
      .replaceAll(RegExp(r'(\d),(\d{3})(?!\d)'), r'$1$2')
      .split(' ');
  final List<_NumAt> cands = <_NumAt>[];
  for (int i = 0; i < tk.length; i++) {
    final _NumAt? r = _numberAt(tk, i);
    if (r != null && r.value > 0) {
      cands.add(r);
      i = r.to - 1;
    }
  }
  if (cands.isEmpty) return null;
  final List<_NumAt> marked = <_NumAt>[];
  for (final _NumAt c in cands) {
    final String? nx = c.to < tk.length ? tk[c.to] : null;
    final String? pv = c.from > 0 ? tk[c.from - 1] : null;
    if ((nx != null && _currencyWord.hasMatch(nx)) ||
        (pv != null && _currencyBefore.hasMatch(pv))) {
      marked.add(c);
    }
  }
  if (marked.length == 1) {
    return _Amt(marked.first.value, marked.first.from, marked.first.to, false,
        <double>[marked.first.value]);
  }
  if (marked.length > 1) {
    return _Amt(
      marked.first.value,
      marked.first.from,
      marked.first.to,
      true,
      marked.map((_NumAt x) => x.value).toList(),
    );
  }
  // No currency word at all. A figure followed by a counting word is a count,
  // not money: "اتنين قهوة" is two coffees.
  if (cands.length == 1 &&
      cands.first.to < tk.length &&
      _countWord.hasMatch(tk[cands.first.to])) {
    return _Amt(cands.first.value, cands.first.from, cands.first.to, true,
        <double>[cands.first.value]);
  }
  return _Amt(
    cands.first.value,
    cands.first.from,
    cands.first.to,
    cands.length > 1,
    cands.map((_NumAt x) => x.value).toList(),
  );
}

final RegExp _income = RegExp(
  r'(قبضت|قبض|استلمت|استلم|جالي|جاني|جاتلي|اتحول لي|اتحوّل|دخل لي|دخلي|مرتب|راتب|مكافا|بونص|رجع لي|رجعولي|ريفند|اتسلمت|received|salary|paid me|got paid|income|earned|refund|bonus|deposit)',
);
final RegExp _move = RegExp(r'(حولت|تحويل|حول |transfer|moved to)');

/// The app's own category tree ids, with the words that name them.
const List<List<Object>> _categoryWords = <List<Object>>[
  <Object>['groceries', r'(بقاله|سوبر ماركت|سوبرماركت|هايبر|كارفور|خضار|فاكهه|فاكهة|اسبينيس|مترو ماركت|عطار|groceries|grocery|supermarket|carrefour|spinneys)'],
  <Object>['restaurants', r'(مطعم|عشاء|غدا|غداء|فطار|فطور|اكل بره|كشري|بيتزا|برجر|restaurant|lunch|dinner|breakfast|pizza|burger|kfc|mcdonald)'],
  <Object>['coffee', r'(قهوه|كافيه|ستاربكس|كوفي|نسكافيه|coffee|cafe|starbucks)'],
  <Object>['delivery', r'(طلبات|دليفري|ديليفري|توصيل اكل|delivery|talabat|elmenus|المنيوز)'],
  <Object>['fuel', r'(بنزين|سولار|وقود|fuel|petrol|gasoline)'],
  <Object>['taxi', r'(اوبر|تاكسي|كريم|انديرايف|اندرايف|مشوار|uber|taxi|careem|indrive)'],
  <Object>['pharmacy', r'(صيدليه|دوا|ادويه|pharmacy|medicine)'],
  <Object>['doctor', r'(دكتور|طبيب|كشف|عياده|doctor|clinic)'],
  <Object>['electricity', r'(كهربا|كهرباء|electric)'],
  <Object>['water', r'(مياه|ميه الشرب|water bill)'],
  <Object>['internet', r'(انترنت|النت|(^| )نت( |$)|راوتر|internet|wifi)'],
  <Object>['mobile', r'(رصيد|فودافون|اورنج|اتصالات|وي |موبايل|mobile|vodafone|orange|etisalat)'],
  <Object>['rent', r'(ايجار|rent)'],
  <Object>['gym', r'(جيم|نادي|gym)'],
];

const List<List<Object>> _dayWords = <List<Object>>[
  <Object>[r'(اول امبارح|اول امس|يومين فاتوا|day before yesterday)', 2],
  <Object>[r'(امبارح|امس|yesterday)', 1],
];

/// Read a spoken sentence into an entry.
///
/// [categoryIds] is the account's own tree: a category is only suggested when
/// the account really has it, so the sheet never shows a category that is not
/// his. [accountNames] are the accounts he holds, matched by name only - a
/// sentence that names none leaves the account alone rather than guessing.
SpokenEntry spokenEntry(
  String text, {
  DateTime? today,
  List<String> categoryIds = const <String>[],
  List<MapEntry<String, String>> accountNames =
      const <MapEntry<String, String>>[],
}) {
  final String n = spokenNorm(text);
  if (n.isEmpty) return const SpokenEntry();
  final DateTime now = today ?? DateTime.now();

  final _Amt? a = _findAmount(n);
  final bool transfer = _move.hasMatch(n);

  // The account's name inside the sentence is not part of what he bought.
  String withoutAccounts = n;
  for (final MapEntry<String, String> ac in accountNames) {
    final String x = spokenNorm(ac.value);
    if (x.isNotEmpty) withoutAccounts = withoutAccounts.split(x).join(' ');
  }
  final String type = _income.hasMatch(withoutAccounts) ? 'in' : 'out';

  String category = '';
  for (final List<Object> row in _categoryWords) {
    final String id = row[0] as String;
    if (categoryIds.isNotEmpty && !categoryIds.contains(id)) continue;
    if (RegExp(row[1] as String).hasMatch(n)) {
      category = id;
      break;
    }
  }

  String account = '';
  for (final MapEntry<String, String> ac in accountNames) {
    final String x = spokenNorm(ac.value);
    if (x.isNotEmpty && n.contains(x)) {
      if (account.isEmpty || x.length > spokenNorm(account).length) {
        account = ac.key;
      }
    }
  }

  int off = 0;
  for (final List<Object> d in _dayWords) {
    if (RegExp(d[0] as String).hasMatch(n)) {
      off = d[1] as int;
      break;
    }
  }

  return SpokenEntry(
    amount: a == null ? null : double.parse(a.value.toStringAsFixed(2)),
    type: type,
    categoryId: category,
    accountId: account,
    note: text.replaceAll(RegExp(r'\s+'), ' ').trim(),
    date: DateTime(now.year, now.month, now.day).subtract(Duration(days: off)),
    transfer: transfer,
    ambiguous: a?.ambiguous ?? false,
    candidates: a?.all ?? const <double>[],
  );
}
