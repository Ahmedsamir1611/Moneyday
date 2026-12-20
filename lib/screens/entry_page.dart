import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'accounts_screen.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../design/motion.dart';
import '../design/refusal.dart';
import '../data/attachments.dart';
import '../data/format.dart';
import '../data/receipt.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../data/voice.dart';
import '../design/theme.dart';
import 'scroll_time_picker.dart';
import 'category_manage.dart';
import '../design/tokens.dart';
import '../design/category_pic.dart';
import '../i18n/strings.dart';

/// The entry form as the web app has it: a full page with a bar at the top, the
/// type switch, the amount as the big number you tap to open the keypad, then
/// the rest of the fields. Opened from the quick tiles, Activity's add, a row
/// tap (edit), and the Transfer button on Accounts.
Future<void> showEntryPage(
  BuildContext context, {
  required MoneyStore store,
  String type = 'out',
  Entry? entry,
  DateTime? now,
}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      EntryPage(
        store: store,
        type: type,
        entry: entry,
        now: now,
        p: scope.palette,
        t: scope.strings,
      ),
    ),
  );
}

class EntryPage extends StatefulWidget {
  const EntryPage({
    super.key,
    required this.store,
    required this.type,
    required this.p,
    required this.t,
    this.entry,
    this.now,
  });

  final MoneyStore store;
  final String type;
  final Entry? entry;

  /// The moment a new entry starts on. Left null by the app, which means now;
  /// a capture passes a fixed one so the sheet it photographs is the same every
  /// run.
  final DateTime? now;
  final Palette p;
  final MoneyStrings t;

  @override
  State<EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends State<EntryPage> {
  late String _type = widget.entry?.type ?? widget.type;
  late String _amountText = widget.entry == null
      ? ''
      : formatMoney(widget.entry!.amount);
  late final TextEditingController _merchant = TextEditingController(
    text: widget.entry?.merchant ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.entry?.description ?? '',
  );
  late final TextEditingController _tagInput = TextEditingController();

  /// The keypad's expression, digits and operators, e.g. "120+45". The amount
  /// box always shows what it works out to, so the box stays a number.
  String _expr = '';
  bool _afterEquals = false;

  /// Listening for a spoken entry, and the sentence as it is being recognised.
  bool _listening = false;
  bool _sending = false;

  /// True from the tap on the tick until the answer is on the screen. A second
  /// tap while the first one is still going is the same save, not a second row:
  /// two taps made two Uber rows for 30 in the same minute.
  bool _saving = false;

  /// The id this form will be written under, made once.
  ///
  /// It used to be made inside the save, so a retry after a refusal wrote a
  /// second row beside the first: the same movement, twice. A draft keeps its
  /// id from the moment the form opens, so every attempt - and every retry -
  /// names the same row and the account can only hold one of it.
  String? _draftId;
  String get _id => widget.entry?.id ?? (_draftId ??= widget.store.nextEntryId());
  String _heard = '';

  /// Set once he picks a category himself, which ends the suggestion here.
  bool _pickedManually = false;
  late List<String> _tags = List<String>.of(
    widget.entry?.tags ?? const <String>[],
  );

  /// The entry's moment, picked rather than typed. A calendar and a clock
  /// cannot produce a date that does not exist, which the text field could.
  late DateTime _when = _readWhen();
  late String _categoryId = widget.entry?.categoryId ?? '';
  late String _accountId = widget.entry?.accountId ?? _firstAccount();
  late String _toAccountId = widget.entry?.toAccountId ?? _secondAccount();
  String _error = '';
  bool _confirmDelete = false;
  bool _keypad = false;
  String _lastMerchant = '';

  /// The key of the one picture attached to this entry, or empty for none. The
  /// bytes stay in the attachment store; the ledger only ever holds the key.
  late String _pic = widget.entry?.pic ?? '';

  /// A read in flight, and what it found. Nothing is written into the entry
  /// until he presses the button that says to.
  bool _reading = false;
  ReceiptRead? _read;

  @override
  void initState() {
    super.initState();
    // The suggestion follows what he types, so the row repaints on each
    // keystroke instead of waiting for something else to rebuild the page.
    _merchant.addListener(_onMerchantChanged);
    _rememberedAccount();
  }

  /// The account he entered into last, so a day of entries does not start with
  /// a picker every time. Falls back to the entry's own account, then the first.
  Future<void> _rememberedAccount() async {
    if (widget.entry != null) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? last = prefs.getString('money-tracker.last-account.v1');
      if (!mounted || last == null || last.isEmpty) return;
      final bool exists = widget.store.data.accounts.any(
        (Account a) => a.id == last,
      );
      if (!exists) return;
      setState(() {
        _accountId = last;
        if (_toAccountId == last) _toAccountId = _secondAccount();
      });
    } catch (_) {
      // No remembered account is not a problem worth reporting.
    }
  }

  Future<void> _rememberAccount(String id) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('money-tracker.last-account.v1', id);
    } catch (_) {}
  }

  DateTime _readWhen() {
    final DateTime now = widget.now ?? DateTime.now();
    int y = now.year;
    int m = now.month;
    int d = now.day;
    int hh = now.hour;
    int mm = now.minute;
    final String ds = widget.entry?.date ?? '';
    final String ts = widget.entry?.time ?? '';
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(ds)) {
      y = int.parse(ds.substring(0, 4));
      m = int.parse(ds.substring(5, 7));
      d = int.parse(ds.substring(8, 10));
    }
    if (RegExp(r'^\d{1,2}:\d{2}$').hasMatch(ts)) {
      final List<String> parts = ts.split(':');
      hh = int.parse(parts[0]);
      mm = int.parse(parts[1]);
    }
    return DateTime(y, m, d, hh, mm);
  }

  String _dateStr() =>
      '${_when.year.toString().padLeft(4, '0')}-${_when.month.toString().padLeft(2, '0')}-${_when.day.toString().padLeft(2, '0')}';

  String _timeStr() =>
      '${_when.hour.toString().padLeft(2, '0')}:${_when.minute.toString().padLeft(2, '0')}';

  /// Readable, and in the language's own month names rather than a pattern.
  String _dateLabel(bool ar) {
    final String name = (ar
        ? kMonthNamesAr
        : kMonthNames)[(_when.month - 1).clamp(0, 11)];
    return ar
        ? localizeDigits('${_when.day} $name ${_when.year}')
        : '${_when.day} ${name.substring(0, 3)} ${_when.year}';
  }

  String _timeLabel(bool ar) {
    // The same formatter Activity uses, so one entry never shows ٦:٤٨ PM here
    // and ٦:٤٨ م there.
    return formatTime(_timeStr(), ar: ar);
  }

  Future<void> _pickDate(Palette p, MoneyStrings t) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 1, 12, 31),
      // The ring on today comes from the clock, not from the entry's date.
      currentDate: now,
      builder: (BuildContext c, Widget? child) => Theme(
        data: Theme.of(c).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: kAccent,
            brightness: p.bright ? Brightness.light : Brightness.dark,
          ),
          datePickerTheme: DatePickerThemeData(
            backgroundColor: p.surface,
            headerBackgroundColor: p.surface2,
            headerForegroundColor: p.ink,
            // The newer Material 3 proportions: a large date, quiet labels,
            // roomier cells and a 28 corner, rather than the tighter older
            // dialog.
            headerHeadlineStyle: MoneyText.base(
              p,
              size: 32,
              w: FontWeight.w700,
              height: 1.1,
              tracking: -0.02,
            ),
            headerHelpStyle: MoneyText.base(
              p,
              size: 12,
              w: FontWeight.w600,
              color: p.ink3,
              height: 1.2,
              tracking: 0.02,
            ),
            weekdayStyle: MoneyText.base(
              p,
              size: 12.5,
              w: FontWeight.w600,
              color: p.ink3,
              height: 1.2,
              tracking: 0,
            ),
            dayStyle: MoneyText.base(
              p,
              size: 14.5,
              w: FontWeight.w500,
              height: 1.2,
              tracking: 0,
            ),
            yearStyle: MoneyText.base(
              p,
              size: 14.5,
              w: FontWeight.w600,
              height: 1.2,
              tracking: 0,
            ),
            todayBorder: BorderSide(color: p.ink3, width: 1),
            todayForegroundColor: WidgetStatePropertyAll<Color>(p.ink2),
            dayForegroundColor: WidgetStateProperty.resolveWith<Color?>(
              (Set<WidgetState> st) =>
                  st.contains(WidgetState.selected) ? Colors.white : p.ink,
            ),
            dayBackgroundColor: WidgetStateProperty.resolveWith<Color?>(
              (Set<WidgetState> st) =>
                  st.contains(WidgetState.selected) ? kAccent : null,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: p.accentText,
              textStyle: MoneyText.base(
                p,
                size: 14,
                w: FontWeight.w600,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null) return;
    setState(
      () => _when = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _when.hour,
        _when.minute,
      ),
    );
  }

  Future<void> _pickTime(Palette p, MoneyStrings t) async {
    final TimeOfDay? picked = await showScrollTimePicker(
      context,
      p: p,
      t: t,
      initial: TimeOfDay(hour: _when.hour, minute: _when.minute),
    );
    if (picked == null) return;
    setState(
      () => _when = DateTime(
        _when.year,
        _when.month,
        _when.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  void _onMerchantChanged() {
    final String next = _merchant.text.trim().toLowerCase();
    if (next == _lastMerchant || !mounted) return;
    setState(() => _lastMerchant = next);
  }

  String _firstCategory(String type) {
    final List<Category> leaves = _leavesOf(type == 'in');
    return leaves.isEmpty ? '' : leaves.first.id;
  }

  /// The leaves of one side of the tree: what an entry can actually point at.
  ///
  /// The side is read from the main category's own identity rather than from
  /// the id 'income' alone: on the account every id is a uuid, so the name
  /// matched nothing and the income side listed no categories at all.
  List<Category> _leavesOf(bool income) {
    final List<Category> out = <Category>[];
    for (final Category m in widget.store.data.categories) {
      if (!m.isMain) continue;
      if (isIncomeTree(m) != income) continue;
      out.addAll(widget.store.data.childrenOf(m.id));
    }
    return out;
  }

  String _firstAccount() => widget.store.data.accounts.isEmpty
      ? ''
      : widget.store.data.accounts.first.id;

  String _secondAccount() {
    final List<Account> a = widget.store.data.accounts;
    return a.length > 1 ? a[1].id : '';
  }

  /// What he typed into the picker's search. Kept on the page so the sheet's
  /// list can filter without rebuilding the sheet itself.
  final ValueNotifier<String> _catQuery = ValueNotifier<String>('');

  /// Which parents are open in the category picker. Same behaviour as the
  /// category screen in Settings: a parent starts closed, its arrow opens it,
  /// and the row itself picks the parent.
  final Set<String> _openCats = <String>{};

  List<Category> get _cats => _leavesOf(_type == 'in');

  @override
  void dispose() {
    _catQuery.dispose();
    _merchant.removeListener(_onMerchantChanged);
    _merchant.dispose();
    _description.dispose();
    _tagInput.dispose();

    super.dispose();
  }

  void _setType(String type) {
    setState(() {
      _type = type;
      if (type != 'xfer') _categoryId = _firstCategory(type);
      _error = '';
    });
  }

  double get _amountValue =>
      double.tryParse(toLatinDigits(_amountText).replaceAll(',', '')) ?? 0;

  static const String _ops = '÷×−+';

  /// The number being typed after the last operator.
  String get _operand => _expr.split(RegExp(r'[÷×−+]')).last;

  void _key(String k) {
    setState(() {
      if (k == 'back') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
        _afterEquals = false;
      } else if (k == '=') {
        _expr = _plain(_eval(_expr));
        _afterEquals = true;
      } else if (_ops.contains(k)) {
        _pressOp(k);
      } else {
        _pressDigit(k);
      }
      _syncAmount();
    });
  }

  void _pressDigit(String k) {
    if (_afterEquals) {
      _expr = '';
      _afterEquals = false;
    }
    final String op = _operand;
    if (k == '00') {
      if (op.isEmpty || op == '0') return;
      if (op.replaceAll('.', '').length >= 9) return;
      _expr = '${_expr}00';
      return;
    }
    if (k == '.') {
      if (op.contains('.')) return;
      _expr = op.isEmpty ? '${_expr}0.' : '$_expr.';
      return;
    }
    if (op == '0') {
      _expr = '${_expr.substring(0, _expr.length - 1)}$k';
      return;
    }
    if (op.replaceAll('.', '').length >= 9) return;
    _expr = '$_expr$k';
  }

  /// A new operator replaces one the expression already ends with, so a stray
  /// second tap cannot build "120++". With nothing typed yet it starts from the
  /// amount already in the box, so opening the keypad never loses it.
  void _pressOp(String k) {
    _afterEquals = false;
    if (_expr.isEmpty) {
      final double start = _amountValue;
      if (start <= 0) return;
      _expr = _plain(start);
    }
    if (RegExp(r'[÷×−+]$').hasMatch(_expr)) {
      _expr = '${_expr.substring(0, _expr.length - 1)}$k';
      return;
    }
    _expr = '$_expr$k';
  }

  /// Keeps the amount box on the evaluated number while he types.
  void _syncAmount() {
    _amountText = _expr.isEmpty ? '' : _plain(_eval(_expr));
  }

  /// × and ÷ first, then + and − across them, the way a phone calculator reads.
  /// A trailing operator is ignored, so "120+" works out to 120, and dividing
  /// by zero leaves the number alone instead of blanking the field.
  double _eval(String expr) {
    final String src = expr.replaceFirst(RegExp(r'[÷×−+]+$'), '');
    if (src.isEmpty) return 0;
    double termValue(String term) {
      final List<String> nums = term.split(RegExp(r'[÷×]'));
      final List<String> ops = <String>[
        for (int i = 0; i < term.length; i++)
          if (term[i] == '×' || term[i] == '÷') term[i],
      ];
      double acc = double.tryParse(nums.first) ?? 0;
      for (int i = 0; i < ops.length; i++) {
        final double n = double.tryParse(nums[i + 1]) ?? 0;
        if (ops[i] == '×') {
          acc *= n;
        } else if (n != 0) {
          acc /= n;
        }
      }
      return acc;
    }

    final List<String> terms = <String>[];
    final StringBuffer cur = StringBuffer();
    for (int i = 0; i < src.length; i++) {
      final String ch = src[i];
      if (ch == '+' || ch == '−') {
        terms.add(cur.toString());
        cur.clear();
        terms.add(ch);
      } else {
        cur.write(ch);
      }
    }
    terms.add(cur.toString());

    double total = termValue(terms.first);
    for (int i = 1; i < terms.length; i += 2) {
      final double v = termValue(terms[i + 1]);
      total = terms[i] == '+' ? total + v : total - v;
    }
    return total;
  }

  /// A plain number string: at most two decimals, no trailing zeros.
  String _plain(double v) {
    String s = double.parse(v.toStringAsFixed(2)).toStringAsFixed(2);
    if (s.endsWith('00')) s = s.substring(0, s.length - 3);
    if (s.endsWith('0') && s.contains('.')) s = s.substring(0, s.length - 1);
    return s;
  }

  /// Says why a save did not happen, in the middle of the screen, and leaves
  /// the page exactly as it was. The last refusal stays on the state so the
  /// field it belongs to keeps its mark, and no line is drawn under the form.
  Future<bool> _refuse(String reason, {bool offerRetry = false}) async {
    if (!mounted) return false;
    setState(() => _error = reason);
    return showRefusal(
      context,
      p: widget.p,
      t: widget.t,
      reason: reason,
      offerRetry: offerRetry,
    );
  }

  /// Saves once, and again if he asked to try again. The guard is the promise
  /// that the tick is one save: a second tap while the first is still in the
  /// air does nothing, and a retry is the same row with the same id.
  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    try {
      while (await _attemptSave()) {}
    } finally {
      _saving = false;
    }
  }

  /// One save. True when the refusal offered a retry and he took it.
  Future<bool> _attemptSave() async {
    final double amount = _amountValue;
    if (amount <= 0) {
      await _refuse(widget.t.errAmount);
      return false;
    }
    final String date = _dateStr();
    if (widget.store.data.accounts.isEmpty || _accountId.isEmpty) {
      await _refuse(widget.t.errAccount);
      return false;
    }
    if (_type == 'xfer' &&
        (_toAccountId.isEmpty || _toAccountId == _accountId)) {
      await _refuse(widget.t.errSameAccount);
      return false;
    }
    if (_type != 'xfer' && _effectiveCategoryId.isEmpty) {
      await _refuse(widget.t.errCategory);
      return false;
    }
    final Entry entry = Entry(
      id: _id,
      date: date,
      amount: amount,
      type: _type,
      categoryId: _type == 'xfer' ? '' : _effectiveCategoryId,
      accountId: _accountId,
      toAccountId: _type == 'xfer' ? _toAccountId : '',
      merchant: _merchant.text.trim(),
      description: _description.text.trim(),
      month: date.substring(0, 7),
      time: _timeStr(),
      tags: _tags,
      pic: _pic,
    );
    // The screen stays open when the store refuses the row, so a refusal is
    // never mistaken for a save.
    final bool written = await widget.store.upsertEntry(entry);
    if (!written) {
      // The reason is the store's, and it is the answer to the tap: a popup
      // over this page, with the page still holding what he wrote.
      await _refuse(
        widget.store.lastRefusal.isEmpty
            ? widget.t.serverRefused
            : widget.store.lastRefusal,
      );
      return false;
    }
    await _rememberAccount(_accountId);
    // The screen closes on the row he can already see. The account is written
    // in the background - one insert, not a whole month pulled and pushed on
    // the frame he tapped - and a row the account refuses comes off the list
    // with the database's own sentence in a toast. Nothing here waits on the
    // network, so recording a coffee is a tap, not a second of waiting.
    if (mounted) Navigator.of(context).pop();
    return false;
  }

  Future<void> _delete() async {
    final MoneyStrings t = widget.t;
    final String? error = await widget.store.deleteEntryEverywhere(
      widget.entry!.id,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.store.showToast(error ?? t.deletedToast);
  }

  String _title(MoneyStrings t) {
    if (widget.entry != null)
      return _type == 'xfer' ? t.transferTitle : t.editTitle;
    return _type == 'xfer' ? t.transferTitle : t.addTitle;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = t.ar;
    final String sub = _type == 'xfer'
        ? t.transferType
        : monthLabel(widget.entry?.month ?? _dateStr().substring(0, 7), ar: ar);

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              _bar(p, t, sub),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    Space.page,
                    4,
                    Space.page,
                    24 + bottomInset(context),
                  ),
                  children: <Widget>[
                    _typeSwitch(p, t),
                    const SizedBox(height: 16),
                    _bigAmount(p, t),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        _keypad && _expr.isNotEmpty
                            ? localizeDigits(
                                _expr.replaceAllMapped(
                                  RegExp(r'[÷×−+]'),
                                  (Match m) => ' ${m[0]} ',
                                ),
                              )
                            : t.tapAmount,
                        textDirection: TextDirection.ltr,
                        textAlign: t.ar ? TextAlign.right : TextAlign.left,
                        style: MoneyText.base(
                          p,
                          size: 12,
                          color: _keypad && _expr.isNotEmpty ? p.ink2 : p.ink3,
                          height: 1.4,
                          tracking: 0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_type == 'xfer') ...<Widget>[
                      _accountField(
                        p,
                        t.fromAccount,
                        _accountId,
                        _toAccountId,
                        (String id) {
                          setState(() {
                            _accountId = id;
                            if (_toAccountId == id) _toAccountId = '';
                          });
                        },
                      ),
                      const SizedBox(height: 16),
                      _accountField(p, t.toAccount, _toAccountId, _accountId, (
                        String id,
                      ) {
                        setState(() => _toAccountId = id);
                      }),
                    ] else ...<Widget>[
                      _label(p, t.category),
                      const SizedBox(height: 8),
                      _categoryControl(p, t, ar),
                    ],
                    const SizedBox(height: 18),
                    _field(
                      p,
                      t.merchantLabel,
                      _merchant,
                      TextInputType.text,
                      t.merchantHint,
                    ),
                    const SizedBox(height: 16),
                    _field(
                      p,
                      t.descriptionLabel,
                      _description,
                      TextInputType.text,
                      t.descriptionHint,
                    ),
                    const SizedBox(height: 16),
                    _label(p, t.tagsLabel),
                    const SizedBox(height: 8),
                    if (_tags.isNotEmpty) ...<Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final String tag in _tags)
                            GestureDetector(
                              onTap: () => setState(
                                () => _tags = _tags
                                    .where((String x) => x != tag)
                                    .toList(),
                              ),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  8,
                                  10,
                                  8,
                                ),
                                decoration: BoxDecoration(
                                  color: p.surface2,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: p.ring),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      tag,
                                      style: MoneyText.base(
                                        p,
                                        size: 12,
                                        w: FontWeight.w600,
                                        color: p.ink2,
                                        height: 1.2,
                                        tracking: 0,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.close_rounded,
                                      size: 12,
                                      color: p.ink3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    _tagsRow(p, t),
                    const SizedBox(height: 16),
                    _photoRow(p, t),
                    const SizedBox(height: 16),
                    _receiptRow(p, t),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: _pickerTile(
                            p,
                            t.dateLabel,
                            _dateLabel(ar),
                            Icons.calendar_today_rounded,
                            () => _pickDate(p, t),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _pickerTile(
                            p,
                            t.timeLabel,
                            _timeLabel(ar),
                            Icons.access_time_rounded,
                            () => _pickTime(p, t),
                          ),
                        ),
                      ],
                    ),
                    if (_type != 'xfer') ...<Widget>[
                      const SizedBox(height: 16),
                      _accountField(p, t.account, _accountId, '', (String id) {
                        setState(() => _accountId = id);
                      }),
                    ],
                    if (widget.entry != null) ...<Widget>[
                      const SizedBox(height: 22),
                      Container(height: 1, color: p.ring),
                      if (_confirmDelete)
                        SizedBox(
                          height: 46,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  t.confirmDeleteEntry,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MoneyText.base(
                                    p,
                                    size: 12.5,
                                    w: FontWeight.w500,
                                    color: p.ink2,
                                    height: 1.3,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              GestureDetector(
                                onTap: _delete,
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    t.confirmYes,
                                    style: MoneyText.base(
                                      p,
                                      size: 13,
                                      w: FontWeight.w700,
                                      color: p.neg,
                                      height: 1.2,
                                      tracking: 0,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _confirmDelete = false),
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    t.confirmNo,
                                    style: MoneyText.link(p),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        GestureDetector(
                          onTap: () => setState(() => _confirmDelete = true),
                          behavior: HitTestBehavior.opaque,
                          child: SizedBox(
                            height: 44,
                            width: double.infinity,
                            child: Center(
                              child: Text(
                                t.delete,
                                style: MoneyText.base(
                                  p,
                                  size: 13,
                                  w: FontWeight.w600,
                                  color: p.neg,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (_keypad) _pad(p, t),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(Palette p, MoneyStrings t, String sub) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.ring),
              ),
              child: Icon(
                widget.t.ar
                    ? Icons.chevron_right_rounded
                    : Icons.chevron_left_rounded,
                size: 20,
                color: p.ink,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Text(
                    _title(t),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 15.5,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    // While the phone is listening the line shows the sentence
                    // as it arrives, so he can see it is hearing him rather
                    // than watching a spinner that says nothing.
                    // The recogniser hands back Latin digits; the line he reads
                    // follows the interface like every other figure.
                    _listening || _heard.isNotEmpty
                        ? localizeDigits(_heard)
                        : sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink2,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Speak the entry instead of typing it. The phone's own recogniser
          // listens; what it heard is filled into the fields that are still
          // empty, and anything already typed is left exactly as it is.
          GestureDetector(
            onTap: _listening ? null : _startVoice,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _listening
                    ? kAccent.withValues(alpha: 0.18)
                    : p.surface2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _listening ? kAccent : p.ring),
              ),
              child: Icon(
                _listening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                size: 20,
                color: _listening ? kAccent : p.ink2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _save,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: kAccent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// One listening session. It never blocks the sheet: the fields stay usable
  /// while the phone listens, and nothing is saved by speaking.
  Future<void> _startVoice() async {
    final MoneyStrings t = widget.t;
    setState(() {
      _listening = true;
      _heard = '';
    });
    final VoiceResult r = await VoiceInput.listen(
      locale: widget.t.ar ? 'ar_EG' : 'en_US',
      onPartial: (String s) {
        if (mounted) setState(() => _heard = s);
      },
    );
    if (!mounted) return;
    setState(() => _listening = false);
    if (!r.ok) {
      // The reason decides the words: a permission the app does not hold, a
      // phone with no recogniser, or a recogniser with no Arabic are three
      // different things to do something about.
      widget.store.showToast(switch (r.error) {
        'permission' => t.voiceNoMic,
        'no-recognizer' => t.voiceNoRecognizer,
        'no-language' => t.voiceNoLanguage,
        '' => t.voiceNothing,
        _ => t.voiceFailed,
      });
      return;
    }
    final VoiceFill fill = readSpokenEntry(r.text);
    final VoiceEdit edit = voiceEditFor(
      fill,
      amountText: _amountText,
      merchantText: _merchant.text,
    );
    setState(() {
      _heard = fill.heard;
      if (edit.amount != null) {
        _amountText = edit.amount!;
        _expr = '';
      }
      if (edit.merchant != null) _merchant.text = edit.merchant!;
    });
    widget.store.showToast(t.voiceHeard(fill.heard));
  }

  /// A receipt read, offered as a button and shown before it changes anything.
  ///
  /// The picture he picks is read on the server, and what came back is put on
  /// the sheet as a panel: the total, the date, the shop, how sure the reader
  /// was, and how many reads are left today. The entry itself is untouched
  /// until he says to use them, because a wrong total in his ledger is worse
  /// than a receipt he has to type.
  Widget _receiptRow(Palette p, MoneyStrings t) {
    final ReceiptRead? r = _read;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        GestureDetector(
          onTap: _reading ? null : _readReceipt,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.ring),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.receipt_long_rounded,
                  size: 18,
                  color: _reading ? p.ink3 : p.ink2,
                ),
                const SizedBox(width: 10),
                Text(
                  _reading ? t.receiptReading : t.receiptRead,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    w: FontWeight.w600,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (r != null && r.ok) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _receiptLine(p, t.receiptTotal, formatMoney(r.total)),
                if (r.date.isNotEmpty)
                  _receiptLine(p, t.dateLabel, shortDate(r.date, ar: t.ar)),
                if (r.merchant.isNotEmpty)
                  _receiptLine(p, t.merchantLabel, r.merchant),
                if (r.confidence.isNotEmpty)
                  _receiptLine(
                    p,
                    t.receiptConfidence,
                    t.receiptConfidenceWord(r.confidence),
                  ),
                if (r.left >= 0) _receiptLine(p, '', t.receiptLeft(r.left)),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _amountText = _plain(r.total);
                          _expr = '';
                          if (r.date.isNotEmpty) {
                            _when = DateTime(
                              int.parse(r.date.substring(0, 4)),
                              int.parse(r.date.substring(5, 7)),
                              int.parse(r.date.substring(8, 10)),
                              _when.hour,
                              _when.minute,
                            );
                          }
                          if (r.merchant.isNotEmpty && _merchant.text.isEmpty) {
                            _merchant.text = r.merchant;
                          }
                          _read = null;
                        });
                      },
                      child: Text(
                        t.receiptUse,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w700,
                          color: kAccent,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _read = null),
                      child: Text(
                        t.receiptDismiss,
                        style: MoneyText.base(
                          p,
                          size: 13,
                          w: FontWeight.w600,
                          color: p.ink2,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (r != null && !r.ok) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _receiptSentence(t, r.failure),
            style: MoneyText.base(
              p,
              size: 12,
              color: p.ink2,
              height: 1.3,
              tracking: 0,
            ),
          ),
        ],
      ],
    );
  }

  Widget _receiptLine(Palette p, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: <Widget>[
        if (label.isNotEmpty) ...<Widget>[
          Text(
            label,
            style: MoneyText.base(
              p,
              size: 12,
              color: p.ink3,
              height: 1.2,
              tracking: 0,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: MoneyText.base(
              p,
              size: 13,
              w: FontWeight.w600,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ),
      ],
    ),
  );

  String _receiptSentence(MoneyStrings t, ReceiptFailure? why) {
    switch (why) {
      case ReceiptFailure.notSignedIn:
        return t.receiptNoSession;
      case ReceiptFailure.capped:
        return t.receiptCapped;
      case ReceiptFailure.aiQuota:
        return t.receiptAiQuota;
      case ReceiptFailure.unreadable:
        return t.receiptUnreadable;
      case ReceiptFailure.unavailable:
        return t.receiptUnavailable;
      case null:
        return t.receiptUnreadable;
    }
  }

  Future<void> _readReceipt() async {
    setState(() {
      _reading = true;
      _read = null;
    });
    final PickedPicture picked = await pickPicture();
    if (!mounted) return;
    if (picked.error.isNotEmpty) {
      setState(() => _reading = false);
      widget.store.showToast(picked.error);
      return;
    }
    if (picked.cancelled || picked.key.isEmpty) {
      setState(() => _reading = false);
      return;
    }
    final Uint8List? bytes = await readPicture(picked.key);
    if (!mounted) return;
    if (bytes == null || bytes.isEmpty) {
      setState(() {
        _reading = false;
        _read = ReceiptRead.unreadable;
      });
      return;
    }
    final ReceiptRead r = await readReceiptNow(bytes);
    if (!mounted) return;
    setState(() {
      _reading = false;
      _read = r;
      // The picture the receipt was read from becomes the entry's picture, so
      // the row keeps the evidence for the numbers he accepted.
      if (r.ok) _pic = picked.key;
    });
  }

  /// One picture on the entry: added, replaced or taken off, never more than
  /// one. The bytes are shrunk and stored by the phone, and the row keeps the
  /// key, so a saved entry carries a reference and not an image.
  Widget _photoRow(Palette p, MoneyStrings t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(p, t.entryPhotoLabel),
        const SizedBox(height: 8),
        if (_pic.isEmpty)
          GestureDetector(
            onTap: _addPhoto,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                    color: p.ink2,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    t.entryPhotoAdd,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w600,
                      color: p.ink2,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: FutureBuilder<Uint8List?>(
                    future: readPicture(_pic),
                    builder: (BuildContext c, AsyncSnapshot<Uint8List?> shot) =>
                        shot.data == null
                        ? Container(color: p.surface2)
                        : Image.memory(
                            shot.data!,
                            fit: BoxFit.cover,
                            // A stored file that will not decode is a picture
                            // he cannot see, not a reason for the sheet to
                            // break: the tile stays and the key stays.
                            errorBuilder: (
                              BuildContext c,
                              Object e,
                              StackTrace? s,
                            ) => Container(color: p.surface2),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(onPressed: _addPhoto, child: Text(t.entryPhotoChange)),
              TextButton(
                onPressed: () => setState(() => _pic = ''),
                child: Text(t.entryPhotoRemove),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _addPhoto() async {
    final PickedPicture picked = await pickPicture();
    if (!mounted) return;
    if (picked.error.isNotEmpty) {
      widget.store.showToast(picked.error);
      return;
    }
    if (picked.cancelled || picked.key.isEmpty) return;
    setState(() => _pic = picked.key);
  }

  Widget _typeSwitch(Palette p, MoneyStrings t) {
    final List<MapEntry<String, String>> items = <MapEntry<String, String>>[
      MapEntry<String, String>('out', t.expense),
      MapEntry<String, String>('in', t.incomeType),
      MapEntry<String, String>('xfer', t.transferType),
    ];
    final List<IconData> icons = <IconData>[
      Icons.north_east_rounded,
      Icons.south_west_rounded,
      Icons.swap_horiz_rounded,
    ];
    return Row(
      children: <Widget>[
        for (int i = 0; i < items.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
              child: GestureDetector(
                onTap: () => _setType(items[i].key),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _type == items[i].key
                        ? kAccent.withValues(alpha: 0.18)
                        : p.surface2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _type == items[i].key ? kAccent : p.ring,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        icons[i],
                        size: 15,
                        color: _type == items[i].key ? p.accentText : p.ink2,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          items[i].value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: _type == items[i].key
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: _type == items[i].key
                                ? p.accentText
                                : p.ink2,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _bigAmount(Palette p, MoneyStrings t) {
    // A signed zero reads as a bug, so the sign waits for the first digit.
    final String sign = _type == 'xfer' || _amountValue == 0
        ? ''
        : (_type == 'in' ? '+' : '−');
    return GestureDetector(
      onTap: () => setState(() {
        _keypad = !_keypad;
        if (_keypad && _expr.isEmpty && _amountValue > 0)
          _expr = _plain(_amountValue);
      }),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 84,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(Radii.panel),
          border: Border.all(color: _keypad ? kAccent : p.ring),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: <Widget>[
            if (sign.isNotEmpty)
              Padding(
                // The minus rides tight against the digits so it reads as part
                // of the number, not as a separate mark beside it.
                padding: const EdgeInsets.only(right: 2),
                child: Text(
                  sign,
                  style: MoneyText.base(
                    p,
                    size: 24,
                    w: FontWeight.w600,
                    color: p.ink2,
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
              ),
            Text(
              _amountText.isEmpty ? formatCount(0) : formatMoney(_amountValue),
              textDirection: TextDirection.ltr,
              style: MoneyText.base(
                p,
                size: 34,
                w: FontWeight.w700,
                height: 1.1,
                tracking: -0.02,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              // The sheet says the currency the way the rest of the Arabic UI
              // does (ج.م); the code stays Latin in reports and file names.
              currencyLabel(
                widget.store.data.currencyOfAccount(_accountId),
                t.ar,
              ),
              style: MoneyText.base(
                p,
                size: 12.5,
                w: FontWeight.w600,
                color: p.ink2,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pad(Palette p, MoneyStrings t) {
    final List<List<String>> rows = <List<String>>[
      <String>['1', '2', '3', '÷'],
      <String>['4', '5', '6', '×'],
      <String>['7', '8', '9', '−'],
      <String>['00', '0', '.', '+'],
    ];
    return Container(
      padding: EdgeInsets.fromLTRB(10, 10, 10, 12 + bottomInset(context)),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.ring)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final List<String> row in rows)
            Row(
              children: <Widget>[
                // The digits keep their order in both languages, the way a
                // number does; the operator column is what swaps sides.
                Expanded(
                  flex: 3,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: <Widget>[
                        for (final String k in row.take(3))
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: _padKey(p, k, () => _key(k)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: _padKey(p, row[3], () => _key(row[3]), op: true),
                  ),
                ),
              ],
            ),
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: _padKey(p, 'back', () => _key('back')),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: _padKey(
                            p,
                            'done',
                            () => setState(() => _keypad = false),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: _padKey(
                    p,
                    '=',
                    () => _key('='),
                    op: true,
                    equals: true,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _padKey(
    Palette p,
    String k,
    VoidCallback onTap, {
    bool op = false,
    bool equals = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: equals ? kAccent : (op ? p.surface : p.surface2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.ring),
        ),
        child: k == 'back'
            ? Icon(Icons.backspace_outlined, size: 18, color: p.ink)
            : k == 'done'
            ? Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 24,
                // The button is a plain surface, not the accent one, so the
                // chevron follows the theme's ink: white here was invisible on
                // the light theme's surface.
                color: equals ? Colors.white : p.ink,
              )
            : Text(
                // The key still types a Latin figure; only what it shows follows
                // the interface, so the amount he sees and the amount that is
                // parsed never disagree.
                localizeDigits(k),
                style: MoneyText.base(
                  p,
                  size: op ? 20 : 18,
                  w: FontWeight.w600,
                  color: equals ? Colors.white : (op ? p.accentText : p.ink),
                  height: 1.1,
                  tracking: 0,
                ),
              ),
      ),
    );
  }

  void _addTag() {
    final String v = _tagInput.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (v.isEmpty || _tags.length >= 6 || _tags.contains(v)) {
      _tagInput.clear();
      return;
    }
    setState(() {
      _tags = <String>[..._tags, v];
      _tagInput.clear();
    });
  }

  Widget _tagsRow(Palette p, MoneyStrings t) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.ring),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Stack(
                    alignment: t.ar
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    children: <Widget>[
                      TextField(
                        controller: _tagInput,
                        textDirection: t.ar
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        textAlign: t.ar ? TextAlign.right : TextAlign.left,
                        onSubmitted: (String _) => _addTag(),
                        style: MoneyText.base(
                          p,
                          size: 13.5,
                          w: FontWeight.w600,
                          height: 1.3,
                          tracking: 0,
                        ),
                        decoration: const InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                        ),
                      ),
                      // Same treatment as the merchant and note fields: the hint
                      // is drawn on the field's own edge, so the box says it is
                      // a place to type in both directions.
                      IgnorePointer(
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _tagInput,
                          builder:
                              (
                                BuildContext ctx,
                                TextEditingValue v,
                                Widget? _,
                              ) {
                                if (v.text.isNotEmpty)
                                  return const SizedBox.shrink();
                                return Text(
                                  t.tagHint,
                                  style: MoneyText.base(
                                    p,
                                    size: 13,
                                    color: p.ink3,
                                    height: 1.3,
                                    tracking: 0,
                                  ),
                                );
                              },
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: _addTag,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: p.accentText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _label(Palette p, String label) =>
      Text(label.toUpperCase(), style: MoneyText.label(p));

  /// One row that shows the chosen category without opening anything, and a
  /// list behind it with every category and its icon.
  Widget _categoryControl(Palette p, MoneyStrings t, bool ar) {
    final Category? chosen = _chosen;
    final Category? suggested = _suggestion;
    // A suggestion he has not overridden stands in for the default, and is
    // drawn as a suggestion so it cannot be mistaken for a choice he made.
    final bool showSuggestion =
        !_pickedManually && suggested != null && suggested.id != _categoryId;
    final Category? shown = showSuggestion ? suggested : chosen;
    return GestureDetector(
      onTap: () => _openCategoryPicker(p, t, ar),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(12),
          // The one field a save can be refused for says so, in the field.
          border: Border.all(
            color: _missingCategory
                ? p.neg
                : (showSuggestion ? p.accentLine : p.ring),
            width: _missingCategory ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            shown == null
                ? Icon(
                    Icons.category_rounded,
                    size: 19,
                    color: _missingCategory ? p.neg : p.ink3,
                  )
                : _catGlyph(p, shown),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (showSuggestion) ...<Widget>[
                    Text(t.suggestedLabel, style: MoneyText.label(p)),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    shown == null
                        ? (_missingCategory ? t.errCategory : t.chooseCategory)
                        : shown.name(ar),
                    style: MoneyText.base(
                      p,
                      size: 14,
                      w: FontWeight.w600,
                      color: shown == null
                          ? p.ink3
                          : (showSuggestion ? p.accentText : p.ink),
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 18, color: p.ink3),
          ],
        ),
      ),
    );
  }

  /// True while the last save was refused because no category was chosen.
  bool get _missingCategory =>
      _error.isNotEmpty && _error == widget.t.errCategory;

  Widget _catGlyph(Palette p, Category c, {double size = 19, Color? color}) {
    // A picture he chose, then an emoji, then the built-in icon.
    return CategoryMark(
      category: c,
      size: size,
      color: color ?? p.ink2,
      iconFor: categoryIcon,
    );
  }

  /// What the entry will be saved with: his pick if he made one, otherwise the
  /// suggestion, otherwise the default the form opened with.
  String get _effectiveCategoryId =>
      (!_pickedManually && _suggestion != null) ? _suggestion!.id : _categoryId;

  Category? get _chosen {
    for (final Category c in _cats) {
      if (c.id == _effectiveCategoryId) return c;
    }
    return null;
  }

  /// The category his own entries point at for this merchant: most used, and on
  /// a tie the most recent. Nothing here guesses for a merchant he has never
  /// used; no history means no suggestion at all.
  Category? get _suggestion {
    final String merchant = _merchant.text.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    if (merchant.isEmpty) return null;
    final Map<String, int> counts = <String, int>{};
    final Map<String, String> latest = <String, String>{};
    for (final Entry e in widget.store.data.entries) {
      if (e.merchant.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') !=
          merchant)
        continue;
      counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
      final String stamp = '${e.date} ${e.time}';
      if ((latest[e.categoryId] ?? '').compareTo(stamp) < 0)
        latest[e.categoryId] = stamp;
    }
    if (counts.isEmpty) return null;
    String best = counts.keys.first;
    for (final String id in counts.keys) {
      final int a = counts[id]!;
      final int b = counts[best]!;
      if (a > b ||
          (a == b && (latest[id] ?? '').compareTo(latest[best] ?? '') > 0))
        best = id;
    }
    for (final Category c in _cats) {
      if (c.id == best) return c;
    }
    return null;
  }

  Future<void> _openCategoryPicker(Palette p, MoneyStrings t, bool ar) {
    final Category? suggested = _suggestion;
    final TextEditingController search = TextEditingController();
    _catQuery.value = '';
    return showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) {
        // Edit mode is a state of the sheet itself: the page's setState cannot
        // reach inside a modal sheet, so the sheet rebuilds itself.
        bool managing = false;
        return StatefulBuilder(
          builder:
              (
                BuildContext ctx,
                void Function(void Function()) setSheet,
              ) => MoneyScope(
                palette: p,
                strings: t,
                rtl: ar,
                store: widget.store,
                child: Directionality(
                  textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      Space.page,
                      14,
                      Space.page,
                      14 + bottomInset(context),
                    ),
                    decoration: BoxDecoration(
                      color: p.sheet,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(Radii.panel),
                      ),
                      border: Border.all(color: p.ring),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              t.category,
                              style: MoneyText.base(
                                p,
                                size: 15,
                                w: FontWeight.w700,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (suggested != null && !_pickedManually) ...<Widget>[
                          // A suggestion is drawn differently from a choice, so it can
                          // never be mistaken for one he made.
                          GestureDetector(
                            onTap: () {
                              setState(() => _categoryId = suggested.id);
                              Navigator.of(ctx).pop();
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              decoration: BoxDecoration(
                                color: kAccent.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.accentLine),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 16,
                                    color: p.accentText,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          t.suggestedLabel,
                                          style: MoneyText.label(p),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${suggested.name(ar)}  ·  ${t.suggestedBecause}',
                                          style: MoneyText.base(
                                            p,
                                            size: 12.5,
                                            w: FontWeight.w600,
                                            color: p.accentText,
                                            height: 1.25,
                                            tracking: 0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.ring),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: p.ink3,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: search,
                                  style: MoneyText.base(
                                    p,
                                    size: 13.5,
                                    w: FontWeight.w600,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                  onChanged: (String v) => _catQuery.value = v,
                                  decoration: InputDecoration(
                                    isCollapsed: true,
                                    border: InputBorder.none,
                                    hintText: t.search,
                                    hintStyle: MoneyText.base(
                                      p,
                                      size: 13,
                                      color: p.ink3,
                                      height: 1.2,
                                      tracking: 0,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Flexible(
                          child: ValueListenableBuilder<String>(
                            valueListenable: _catQuery,
                            builder: (BuildContext vctx, String q, Widget? _) =>
                                ListView(
                                  shrinkWrap: true,
                                  children: <Widget>[
                                    ..._categoryRows(
                                      p,
                                      t,
                                      ar,
                                      q,
                                      ctx,
                                      managing: managing,
                                      onChanged: () => setSheet(() {}),
                                    ),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        );
      },
    );
  }

  /// The tree as rows: a heading for each main category, then its
  /// sub-categories. While searching the matches are listed flat with the main
  /// category named under each, because the tree shape is no help there.
  List<Widget> _categoryRows(
    Palette p,
    MoneyStrings t,
    bool ar,
    String query,
    BuildContext ctx, {
    bool managing = false,
    VoidCallback? onChanged,
  }) {
    final bool income = _type == 'in';
    final String q = query.trim();
    final List<Widget> rows = <Widget>[];
    for (final Category main in widget.store.data.categories) {
      if (!main.isMain) continue;
      if (isIncomeTree(main) != income) continue;
      final List<Category> kids = widget.store.data.childrenOf(main.id);
      final List<Category> shown = q.isEmpty
          ? kids
          : kids
                .where(
                  (Category c) =>
                      c.en.toLowerCase().contains(q.toLowerCase()) ||
                      c.ar.contains(q),
                )
                .toList();
      if (q.isEmpty) {
        // The parent is a row he can pick, with a 40x40 arrow that opens and
        // closes the sub-categories underneath it. The arrow's tap never
        // reaches the row.
        final bool open = _openCats.contains(main.id);
        final bool onMain = main.id == _effectiveCategoryId;
        rows.add(
          GestureDetector(
            // A parent row opens its own sub-categories in place. It used to
            // select the parent and close the sheet, which left the field
            // reading "Choose a category" because a parent is not a leaf he can
            // file into - and anyone who did not find the arrow could not
            // record an expense at all.
            onTap: () {
              setState(() {
                if (!_openCats.remove(main.id)) _openCats.add(main.id);
              });
              onChanged?.call();
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 8, 10),
              decoration: BoxDecoration(
                // The same card as the Categories screen in Settings: the tile
                // carrying the group's icon, the name, the count underneath,
                // and the chevron on the edge. He could not tell the two
                // levels apart because this row had none of that.
                color: p.surface,
                borderRadius: BorderRadius.circular(Radii.panel),
                border: Border.all(color: onMain ? kAccent : p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: onMain
                          ? kAccent.withValues(alpha: 0.18)
                          : p.surface2,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _catGlyph(
                      p,
                      main,
                      color: onMain ? p.accentText : p.ink2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          main.name(ar),
                          style: MoneyText.base(
                            p,
                            size: 14,
                            w: FontWeight.w700,
                            color: onMain ? p.accentText : p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.childCount(kids.length),
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w500,
                            color: p.ink3,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (kids.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          if (!_openCats.remove(main.id))
                            _openCats.add(main.id);
                        });
                        onChanged?.call();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        child: AnimatedRotation(
                          turns: open ? 0.25 : 0,
                          duration: const Duration(milliseconds: 160),
                          child: Icon(
                            ar
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            size: 18,
                            color: p.ink3,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        if (!open) continue;
      }
      if (shown.isEmpty) continue;
      for (final Category c in shown) {
        final bool on = c.id == _effectiveCategoryId;
        rows.add(
          GestureDetector(
            onTap: managing
                ? () async {
                    await showCategoryManage(
                      context: context,
                      store: widget.store,
                      p: p,
                      t: t,
                      ar: ar,
                      cat: c,
                    );
                    onChanged?.call();
                  }
                : () {
                    setState(() {
                      _categoryId = c.id;
                      _pickedManually = true;
                    });
                    Navigator.of(ctx).pop();
                  },
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: q.isEmpty ? 46 : 54,
              // Under its group, and visibly under it: the children are
              // indented past the tile so the parent card reads as the heading
              // of what follows rather than as another row beside them.
              padding: EdgeInsetsDirectional.only(
                start: q.isEmpty ? 62 : 6,
                end: 6,
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    child: Center(
                      child: _catGlyph(p, c, color: on ? p.accentText : p.ink2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          c.name(ar),
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: on ? FontWeight.w700 : FontWeight.w600,
                            color: on ? p.accentText : p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        if (q.isNotEmpty)
                          Text(
                            main.name(ar),
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              w: FontWeight.w500,
                              color: p.ink3,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (managing)
                    Icon(Icons.edit_outlined, size: 17, color: p.ink3)
                  else if (on)
                    Icon(Icons.check_rounded, size: 18, color: p.accentText),
                ],
              ),
            ),
          ),
        );
      }
    }
    return rows;
  }

  /// A field that opens a picker instead of a keyboard: the date and the time.
  Widget _pickerTile(
    Palette p,
    String label,
    String value,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(p, label),
        const SizedBox(height: 6),
        // Part of the text field's own tap region: with the keyboard up, a tap
        // here belongs to this control, not to the tap that dismisses the
        // keyboard. Without it the first tap only closed the keyboard and the
        // second one opened the picker.
        TextFieldTapRegion(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 15, color: p.ink3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MoneyText.base(
                        p,
                        size: 13,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The account, with its bank mark, opened as a list rather than chips: the
  /// mark is what he recognises at a glance when two accounts share a bank.
  Widget _accountField(
    Palette p,
    String label,
    String accountId,
    String exclude,
    ValueChanged<String> onPick,
  ) {
    final Account? current = widget.store.data.accounts
        .where((Account a) => a.id == accountId)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(p, label),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () async {
            final String? picked = await _pickAccount(p, exclude, accountId);
            if (picked != null) onPick(picked);
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.ring),
            ),
            child: Row(
              children: <Widget>[
                _accountMark(p, current),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    current?.name ?? widget.t.pickAccount,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 13.5,
                      w: FontWeight.w600,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
                if (current != null)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      // The same word the amount line uses: an Arabic sheet
                      // says ج.م in both places, and the code stays Latin in
                      // reports and file names.
                      currencyLabel(
                        widget.store.data.currencyOfAccount(current.id),
                        widget.t.ar,
                      ),
                      style: MoneyText.base(
                        p,
                        size: 11.5,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Icon(Icons.expand_more_rounded, size: 18, color: p.ink3),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _accountMark(Palette p, Account? a) {
    if (a != null && a.icon.isNotEmpty) {
      return Container(
        width: 34,
        height: 34,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Image.asset(a.icon, width: 26, height: 26, fit: BoxFit.contain),
      );
    }
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: p.ring),
      ),
      child: Text(
        (a?.name.isNotEmpty ?? false)
            ? a!.name.characters.first.toUpperCase()
            : '•',
        style: MoneyText.base(
          p,
          size: 14,
          w: FontWeight.w700,
          color: p.ink2,
          height: 1.1,
          tracking: 0,
        ),
      ),
    );
  }

  Future<String?> _pickAccount(Palette p, String exclude, String current) {
    final MoneyStrings t = widget.t;
    final MoneyData d = widget.store.data;
    // A transfer moves one number from one account to another: there is no rate
    // here, and a number never crosses a currency boundary unconverted. So the
    // list offers only accounts in the currency of the other end - which is
    // what stops 200 pounds becoming 200 dollars in a single tap.
    final String want = exclude.isEmpty ? '' : d.currencyOfAccount(exclude);
    final List<Account> offers = exclude.isEmpty
        ? d.accounts
        : d.transferTargets(exclude);
    final bool anyOther = d.accounts.any((Account a) => a.id != exclude);
    return showModalBottomSheet<String>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext c) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            16,
            Space.page,
            16 + bottomInset(context),
          ),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                t.pickAccount,
                style: MoneyText.base(
                  p,
                  size: 16,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: -0.01,
                ),
              ),
              const SizedBox(height: 10),
              // A transfer needs a second account. With only one, this sheet
              // used to open empty - a blank panel with its title pinned at the
              // bottom edge - so a man with one account who tried a transfer
              // reached a dead end with nothing telling him why.
              if (offers.isEmpty) ...<Widget>[
                Text(
                  anyOther && want.isNotEmpty
                      ? t.transferSameCurrency(currencyLabel(want, t.ar))
                      : t.transferNeedsSecond,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    color: p.ink2,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () {
                    Navigator.of(c).pop();
                    showAccountSheet(
                      context,
                      store: widget.store,
                      account: null,
                    );
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      t.addAccount,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        w: FontWeight.w700,
                        color: Colors.white,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                ),
              ],
              for (final Account a in offers)
                GestureDetector(
                  onTap: () => Navigator.of(c).pop(a.id),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 56,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.ring),
                    ),
                    child: Row(
                      children: <Widget>[
                        _accountMark(p, a),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MoneyText.base(
                              p,
                              size: 13.5,
                              w: FontWeight.w600,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            currencyLabel(
                              widget.store.data.currencyOfAccount(a.id),
                              widget.t.ar,
                            ),
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              color: p.ink3,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // One account per entry, so one tick: only the account
                        // this picker is choosing carries the mark.
                        if (a.id == current)
                          Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: p.accentText,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    Palette p,
    String label,
    TextEditingController c,
    TextInputType type,
    String hint, {
    bool numeric = false,
  }) {
    final bool rtl = widget.t.ar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(p, label),
        const SizedBox(height: 6),
        Directionality(
          textDirection: numeric
              ? TextDirection.ltr
              : (rtl ? TextDirection.rtl : TextDirection.ltr),
          child: Stack(
            children: <Widget>[
              TextField(
                controller: c,
                keyboardType: type,
                textDirection: numeric
                    ? TextDirection.ltr
                    : (rtl ? TextDirection.rtl : TextDirection.ltr),
                textAlign: numeric || rtl ? TextAlign.right : TextAlign.left,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  height: 1.3,
                  tracking: 0,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: p.surface2,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: p.ring),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: p.ring),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: kAccent, width: 1.4),
                  ),
                ),
              ),
              // The hint is drawn here instead of through hintText, so it sits
              // on the same edge as the text he types, in both directions.
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: c,
                      builder:
                          (BuildContext ctx, TextEditingValue v, Widget? _) {
                            if (v.text.isNotEmpty)
                              return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Align(
                                alignment: numeric || rtl
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Text(
                                  hint,
                                  style: MoneyText.base(
                                    p,
                                    size: 13,
                                    color: p.ink3,
                                    height: 1.3,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                            );
                          },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
