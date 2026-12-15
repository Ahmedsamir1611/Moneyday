import 'package:flutter/material.dart';
import '../design/motion.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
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
}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      EntryPage(
        store: store,
        type: type,
        entry: entry,
        p: scope.palette,
        t: scope.strings,
      ),
    ),
  );
}

class EntryPage extends StatefulWidget {
  const EntryPage({super.key, required this.store, required this.type, required this.p, required this.t, this.entry});

  final MoneyStore store;
  final String type;
  final Entry? entry;
  final Palette p;
  final MoneyStrings t;

  @override
  State<EntryPage> createState() => _EntryPageState();
}

class _EntryPageState extends State<EntryPage> {
  late String _type = widget.entry?.type ?? widget.type;
  late String _amountText = widget.entry == null ? '' : formatMoney(widget.entry!.amount);
  late final TextEditingController _merchant = TextEditingController(text: widget.entry?.merchant ?? '');
  late final TextEditingController _description = TextEditingController(text: widget.entry?.description ?? '');
  late final TextEditingController _tagInput = TextEditingController();
  /// The keypad's expression, digits and operators, e.g. "120+45". The amount
  /// box always shows what it works out to, so the box stays a number.
  String _expr = '';
  bool _afterEquals = false;
  /// Set once he picks a category himself, which ends the suggestion here.
  bool _pickedManually = false;
  late List<String> _tags = List<String>.of(widget.entry?.tags ?? const <String>[]);
  late final TextEditingController _date = TextEditingController(text: widget.entry?.date ?? _today());
  late final TextEditingController _time = TextEditingController(text: widget.entry?.time ?? _now());
  late String _categoryId = widget.entry?.categoryId ?? '';
  late String _accountId = widget.entry?.accountId ?? _firstAccount();
  late String _toAccountId = widget.entry?.toAccountId ?? _secondAccount();
  String _error = '';
  bool _confirmDelete = false;
  bool _keypad = false;
  String _lastMerchant = '';

  @override
  void initState() {
    super.initState();
    // The suggestion follows what he types, so the row repaints on each
    // keystroke instead of waiting for something else to rebuild the page.
    _merchant.addListener(_onMerchantChanged);
  }

  void _onMerchantChanged() {
    final String next = _merchant.text.trim().toLowerCase();
    if (next == _lastMerchant || !mounted) return;
    setState(() => _lastMerchant = next);
  }

  static String _today() {
    final DateTime n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  static String _now() {
    final DateTime n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  String _firstCategory(String type) {
    for (final Category c in widget.store.data.categories) {
      if (type == 'in' ? c.group == 'income' : c.group != 'income') return c.id;
    }
    return '';
  }

  String _firstAccount() => widget.store.data.accounts.isEmpty ? '' : widget.store.data.accounts.first.id;

  String _secondAccount() {
    final List<Account> a = widget.store.data.accounts;
    return a.length > 1 ? a[1].id : '';
  }

  List<Category> get _cats {
    final bool income = _type == 'in';
    return widget.store.data.categories.where((Category c) => income ? c.group == 'income' : c.group != 'income').toList();
  }

  @override
  void dispose() {
    _merchant.removeListener(_onMerchantChanged);
    _merchant.dispose();
    _description.dispose();
    _tagInput.dispose();
    _date.dispose();
    _time.dispose();
    super.dispose();
  }

  void _setType(String type) {
    setState(() {
      _type = type;
      if (type != 'xfer') _categoryId = _firstCategory(type);
      _error = '';
    });
  }

  double get _amountValue => double.tryParse(_amountText.replaceAll(',', '')) ?? 0;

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

  Future<void> _save() async {
    final double amount = _amountValue;
    if (amount <= 0) {
      setState(() => _error = widget.t.errAmount);
      return;
    }
    final String date = _date.text.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
      setState(() => _error = widget.t.errDate);
      return;
    }
    if (widget.store.data.accounts.isEmpty || _accountId.isEmpty) {
      setState(() => _error = widget.t.errAccount);
      return;
    }
    if (_type == 'xfer' && (_toAccountId.isEmpty || _toAccountId == _accountId)) {
      setState(() => _error = widget.t.errSameAccount);
      return;
    }
    if (_type != 'xfer' && _effectiveCategoryId.isEmpty) {
      setState(() => _error = widget.t.errCategory);
      return;
    }
    final Entry entry = Entry(
      id: widget.entry?.id ?? widget.store.nextEntryId(),
      date: date,
      amount: amount,
      type: _type,
      categoryId: _type == 'xfer' ? '' : _effectiveCategoryId,
      accountId: _accountId,
      toAccountId: _type == 'xfer' ? _toAccountId : '',
      merchant: _merchant.text.trim(),
      description: _description.text.trim(),
      month: date.substring(0, 7),
      time: _time.text.trim().isEmpty ? _now() : _time.text.trim(),
      tags: _tags,
    );
    await widget.store.upsertEntry(entry);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final MoneyStrings t = widget.t;
    await widget.store.deleteEntry(widget.entry!.id);
    if (mounted) Navigator.of(context).pop();
    widget.store.showToast(t.deletedToast);
  }

  String _title(MoneyStrings t) {
    if (widget.entry != null) return _type == 'xfer' ? t.transferTitle : t.editTitle;
    return _type == 'xfer' ? t.transferTitle : t.addTitle;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = t.ar;
    final String sub = _type == 'xfer' ? t.transferType : monthLabel(widget.entry?.month ?? _date.text.trim().substring(0, 7), ar: ar);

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
                  padding: EdgeInsets.fromLTRB(Space.page, 4, Space.page, 24 + bottomInset(context)),
                  children: <Widget>[
                    _typeSwitch(p, t),
                    const SizedBox(height: 16),
                    _bigAmount(p, t),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        _keypad && _expr.isNotEmpty ? _expr.replaceAllMapped(RegExp(r'[÷×−+]'), (Match m) => ' ${m[0]} ') : t.tapAmount,
                        textDirection: TextDirection.ltr,
                        textAlign: t.ar ? TextAlign.right : TextAlign.left,
                        style: MoneyText.base(p, size: 12, color: _keypad && _expr.isNotEmpty ? p.ink2 : p.ink3, height: 1.4, tracking: 0),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_type == 'xfer') ...<Widget>[
                      _label(p, t.fromAccount),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                        for (final Account a in widget.store.data.accounts) _chip(p, a.name, _accountId == a.id, () => setState(() => _accountId = a.id)),
                      ]),
                      const SizedBox(height: 16),
                      _label(p, t.toAccount),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                        for (final Account a in widget.store.data.accounts) _chip(p, a.name, _toAccountId == a.id, () => setState(() => _toAccountId = a.id)),
                      ]),
                    ] else ...<Widget>[
                      _label(p, t.category),
                      const SizedBox(height: 8),
                      _categoryControl(p, t, ar),
                    ],
                    const SizedBox(height: 18),
                    _field(p, t.merchantLabel, _merchant, TextInputType.text, t.merchantHint),
                    const SizedBox(height: 16),
                    _field(p, t.descriptionLabel, _description, TextInputType.text, t.descriptionHint),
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
                              onTap: () => setState(() => _tags = _tags.where((String x) => x != tag).toList()),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                                decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(999), border: Border.all(color: p.ring)),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(tag, style: MoneyText.base(p, size: 12, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0)),
                                    const SizedBox(width: 6),
                                    Icon(Icons.close_rounded, size: 12, color: p.ink3),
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
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: _field(p, t.dateLabel, _date, TextInputType.datetime, 'YYYY-MM-DD', numeric: true)),
                        const SizedBox(width: 12),
                        Expanded(child: _field(p, t.timeLabel, _time, TextInputType.datetime, 'HH:MM', numeric: true)),
                      ],
                    ),
                    if (_type != 'xfer') ...<Widget>[
                      const SizedBox(height: 16),
                      _label(p, t.account),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                        for (final Account a in widget.store.data.accounts) _chip(p, a.name, _accountId == a.id, () => setState(() => _accountId = a.id)),
                      ]),
                    ],
                    if (_error.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      Text(_error, style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: p.neg, height: 1.4, tracking: 0)),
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
                                  style: MoneyText.base(p, size: 12.5, w: FontWeight.w500, color: p.ink2, height: 1.3, tracking: 0),
                                ),
                              ),
                              const SizedBox(width: 14),
                              GestureDetector(
                                onTap: _delete,
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(t.confirmYes, style: MoneyText.base(p, size: 13, w: FontWeight.w700, color: p.neg, height: 1.2, tracking: 0)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => setState(() => _confirmDelete = false),
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(t.confirmNo, style: MoneyText.link(p)),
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
                              child: Text(t.delete, style: MoneyText.base(p, size: 13, w: FontWeight.w600, color: p.neg, height: 1.2, tracking: 0)),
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
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.ring)),
              child: Icon(widget.t.ar ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, size: 20, color: p.ink),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Text(_title(t), maxLines: 1, overflow: TextOverflow.ellipsis, style: MoneyText.base(p, size: 15.5, w: FontWeight.w700, height: 1.2, tracking: 0)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: MoneyText.base(p, size: 11.5, color: p.ink2, height: 1.2, tracking: 0)),
                ],
              ),
            ),
          ),
          GestureDetector(
            onTap: _save,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.check_rounded, size: 20, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeSwitch(Palette p, MoneyStrings t) {
    final List<MapEntry<String, String>> items = <MapEntry<String, String>>[
      MapEntry<String, String>('out', t.expense),
      MapEntry<String, String>('in', t.incomeType),
      MapEntry<String, String>('xfer', t.transferType),
    ];
    final List<IconData> icons = <IconData>[Icons.north_east_rounded, Icons.south_west_rounded, Icons.swap_horiz_rounded];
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
                    color: _type == items[i].key ? kAccent.withValues(alpha: 0.18) : p.surface2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _type == items[i].key ? kAccent : p.ring),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(icons[i], size: 15, color: _type == items[i].key ? p.accentText : p.ink2),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          items[i].value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(p, size: 12.5, w: _type == items[i].key ? FontWeight.w700 : FontWeight.w600, color: _type == items[i].key ? p.accentText : p.ink2, height: 1.2, tracking: 0),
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
    final String sign = _type == 'xfer' || _amountValue == 0 ? '' : (_type == 'in' ? '+' : '−');
    return GestureDetector(
      onTap: () => setState(() {
        _keypad = !_keypad;
        if (_keypad && _expr.isEmpty && _amountValue > 0) _expr = _plain(_amountValue);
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
                child: Text(sign, style: MoneyText.base(p, size: 24, w: FontWeight.w600, color: p.ink2, height: 1.1, tracking: 0)),
              ),
            Text(
              _amountText.isEmpty ? '0' : formatMoney(_amountValue),
              textDirection: TextDirection.ltr,
              style: MoneyText.base(p, size: 34, w: FontWeight.w700, height: 1.1, tracking: -0.02),
            ),
            const SizedBox(width: 6),
            Text(t.currency, style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: p.ink2, height: 1.2, tracking: 0)),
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
                          child: _padKey(p, 'done', () => setState(() => _keypad = false)),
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
                  child: _padKey(p, '=', () => _key('='), op: true, equals: true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _padKey(Palette p, String k, VoidCallback onTap, {bool op = false, bool equals = false}) {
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
                ? const Icon(Icons.keyboard_arrow_down_rounded, size: 24, color: Colors.white)
                : Text(
                    k,
                    style: MoneyText.base(p, size: op ? 20 : 18, w: FontWeight.w600, color: equals ? Colors.white : (op ? p.accentText : p.ink), height: 1.1, tracking: 0),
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
                    alignment: t.ar ? Alignment.centerRight : Alignment.centerLeft,
                    children: <Widget>[
                      TextField(
                        controller: _tagInput,
                        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
                        textAlign: t.ar ? TextAlign.right : TextAlign.left,
                        onSubmitted: (String _) => _addTag(),
                        style: MoneyText.base(p, size: 13.5, w: FontWeight.w600, height: 1.3, tracking: 0),
                        decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none),
                      ),
                      // Same treatment as the merchant and note fields: the hint
                      // is drawn on the field's own edge, so the box says it is
                      // a place to type in both directions.
                      IgnorePointer(
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _tagInput,
                          builder: (BuildContext ctx, TextEditingValue v, Widget? _) {
                            if (v.text.isNotEmpty) return const SizedBox.shrink();
                            return Text(t.tagHint, style: MoneyText.base(p, size: 13, color: p.ink3, height: 1.3, tracking: 0));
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
                    child: Icon(Icons.add_rounded, size: 18, color: p.accentText),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _label(Palette p, String label) => Text(label.toUpperCase(), style: MoneyText.label(p));

  /// One row that shows the chosen category without opening anything, and a
  /// list behind it with every category and its icon.
  Widget _categoryControl(Palette p, MoneyStrings t, bool ar) {
    final Category? chosen = _chosen;
    final Category? suggested = _suggestion;
    // A suggestion he has not overridden stands in for the default, and is
    // drawn as a suggestion so it cannot be mistaken for a choice he made.
    final bool showSuggestion = !_pickedManually && suggested != null && suggested.id != _categoryId;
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
          border: Border.all(color: showSuggestion ? p.accentLine : p.ring),
        ),
        child: Row(
          children: <Widget>[
            shown == null ? Icon(Icons.category_rounded, size: 19, color: p.ink3) : _catGlyph(p, shown),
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
                    shown == null ? t.chooseCategory : shown.name(ar),
                    style: MoneyText.base(p, size: 14, w: FontWeight.w600, color: shown == null ? p.ink3 : (showSuggestion ? p.accentText : p.ink), height: 1.2, tracking: 0),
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

  Widget _catGlyph(Palette p, Category c, {double size = 19, Color? color}) {
    final Color col = color ?? p.ink2;
    if (c.id.startsWith('u') && c.emoji.isNotEmpty) {
      return Text(c.emoji, style: MoneyText.base(p, size: size - 2, height: 1.1, tracking: 0));
    }
    return Icon(categoryIcon(c.id), size: size, color: col);
  }

  /// What the entry will be saved with: his pick if he made one, otherwise the
  /// suggestion, otherwise the default the form opened with.
  String get _effectiveCategoryId => (!_pickedManually && _suggestion != null) ? _suggestion!.id : _categoryId;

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
    final String merchant = _merchant.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (merchant.isEmpty) return null;
    final Map<String, int> counts = <String, int>{};
    final Map<String, String> latest = <String, String>{};
    for (final Entry e in widget.store.data.entries) {
      if (e.merchant.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') != merchant) continue;
      counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
      final String stamp = '${e.date} ${e.time}';
      if ((latest[e.categoryId] ?? '') .compareTo(stamp) < 0) latest[e.categoryId] = stamp;
    }
    if (counts.isEmpty) return null;
    String best = counts.keys.first;
    for (final String id in counts.keys) {
      final int a = counts[id]!;
      final int b = counts[best]!;
      if (a > b || (a == b && (latest[id] ?? '').compareTo(latest[best] ?? '') > 0)) best = id;
    }
    for (final Category c in _cats) {
      if (c.id == best) return c;
    }
    return null;
  }

  Future<void> _openCategoryPicker(Palette p, MoneyStrings t, bool ar) {
    final Category? suggested = _suggestion;
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => MoneyScope(
        palette: p,
        strings: t,
        rtl: ar,
        store: widget.store,
        child: Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            padding: EdgeInsets.fromLTRB(Space.page, 14, Space.page, 14 + bottomInset(context)),
            decoration: BoxDecoration(
              color: p.sheet,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.panel)),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.category, style: MoneyText.base(p, size: 15, w: FontWeight.w700, height: 1.2, tracking: 0)),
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
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: kAccent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.accentLine),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.auto_awesome_rounded, size: 16, color: p.accentText),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(t.suggestedLabel, style: MoneyText.label(p)),
                                const SizedBox(height: 2),
                                Text('${suggested.name(ar)}  ·  ${t.suggestedBecause}', style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: p.accentText, height: 1.25, tracking: 0)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: <Widget>[
                      for (final Category c in _cats)
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _categoryId = c.id;
                              _pickedManually = true;
                            });
                            Navigator.of(ctx).pop();
                          },
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              children: <Widget>[
                                SizedBox(width: 24, child: Center(child: _catGlyph(p, c, color: c.id == _effectiveCategoryId ? p.accentText : p.ink2))),
                                const SizedBox(width: 12),
                                Expanded(child: Text(c.name(ar), style: MoneyText.base(p, size: 13.5, w: c.id == _effectiveCategoryId ? FontWeight.w700 : FontWeight.w600, color: c.id == _effectiveCategoryId ? p.accentText : p.ink, height: 1.2, tracking: 0))),
                                if (c.id == _effectiveCategoryId) Icon(Icons.check_rounded, size: 18, color: p.accentText),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () => _addCategory(p, t, ar, ctx),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 50,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: <Widget>[
                              SizedBox(width: 24, child: Center(child: Icon(Icons.add_rounded, size: 19, color: kAccent))),
                              const SizedBox(width: 12),
                              Text(t.newCategory, style: MoneyText.base(p, size: 13.5, w: FontWeight.w700, color: p.accentText, height: 1.2, tracking: 0)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addCategory(Palette p, MoneyStrings t, bool ar, BuildContext sheetCtx) async {
    final TextEditingController name = TextEditingController();
    String emoji = '';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setSheet) => MoneyScope(
          palette: p,
          strings: t,
          rtl: ar,
          store: widget.store,
          child: Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                padding: EdgeInsets.fromLTRB(Space.page, 14, Space.page, 14 + bottomInset(context)),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.panel)),
                  border: Border.all(color: p.ring),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(t.newCategory, style: MoneyText.base(p, size: 15, w: FontWeight.w700, height: 1.2, tracking: 0)),
                    const SizedBox(height: 12),
                    Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ring)),
                      child: Row(children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: name,
                            autofocus: true,
                            style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.2, tracking: 0),
                            decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: t.newCategoryHint, hintStyle: MoneyText.base(p, size: 13, color: p.ink3, height: 1.2, tracking: 0)),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Text(t.pickIcon, style: MoneyText.label(p)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final String e in kCategoryEmoji)
                          GestureDetector(
                            onTap: () => setSheet(() => emoji = emoji == e ? '' : e),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: emoji == e ? kAccent.withValues(alpha: 0.18) : p.surface2,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: emoji == e ? kAccent : p.ring),
                              ),
                              child: Text(e, style: MoneyText.base(p, size: 18, height: 1.1, tracking: 0)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () async {
                        final Category? c = await widget.store.addCategory(name.text, emoji);
                        if (c == null) return;
                        final bool existed = !c.id.startsWith('u');
                        setState(() {
                          _categoryId = c.id;
                          _pickedManually = true;
                        });
                        Navigator.of(ctx).pop();
                        Navigator.of(sheetCtx).pop();
                        widget.store.showToast(existed ? t.categoryExisted : t.categoryAdded);
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(12)),
                        child: Text(t.save, style: MoneyText.base(p, size: 13.5, w: FontWeight.w700, color: Colors.white, height: 1.2, tracking: 0)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    name.dispose();
  }

  Widget _chip(Palette p, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: on ? kAccent.withValues(alpha: 0.18) : p.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? kAccent : p.ring),
        ),
        child: Text(
          label,
          style: MoneyText.base(p, size: 12.5, w: on ? FontWeight.w700 : FontWeight.w600, color: on ? p.accentText : p.ink2, height: 1.2, tracking: 0),
        ),
      ),
    );
  }

  Widget _field(Palette p, String label, TextEditingController c, TextInputType type, String hint, {bool numeric = false}) {
    final bool rtl = widget.t.ar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _label(p, label),
        const SizedBox(height: 6),
        Directionality(
          textDirection: numeric ? TextDirection.ltr : (rtl ? TextDirection.rtl : TextDirection.ltr),
          child: Stack(
            children: <Widget>[
              TextField(
                controller: c,
                keyboardType: type,
                textDirection: numeric ? TextDirection.ltr : (rtl ? TextDirection.rtl : TextDirection.ltr),
                textAlign: numeric || rtl ? TextAlign.right : TextAlign.left,
                style: MoneyText.base(p, size: 14, w: FontWeight.w600, height: 1.3, tracking: 0),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: p.surface2,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.ring)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.ring)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: kAccent, width: 1.4)),
                ),
              ),
              // The hint is drawn here instead of through hintText, so it sits
              // on the same edge as the text he types, in both directions.
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: c,
                      builder: (BuildContext ctx, TextEditingValue v, Widget? _) {
                        if (v.text.isNotEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Align(
                            alignment: numeric || rtl ? Alignment.centerRight : Alignment.centerLeft,
                            child: Text(hint, style: MoneyText.base(p, size: 13, color: p.ink3, height: 1.3, tracking: 0)),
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
