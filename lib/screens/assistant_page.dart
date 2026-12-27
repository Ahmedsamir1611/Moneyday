import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/assistant.dart';
import '../data/models.dart';
import '../data/format.dart';
import '../data/period.dart';
import '../data/store.dart';
import '../design/theme.dart';
import '../design/trial_bar.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The assistant: he asks about his own money, and it answers from his rows.
///
/// It can also record one entry per message, and every entry it records is a
/// line under the answer he can undo with one tap. The write goes through the
/// store's own `upsertEntry`, so it is validated, synced and undone exactly
/// like an entry he typed himself. Nothing is written before the line shows,
/// and the line is not dismissible until he has seen it.
Future<void> showAssistant(BuildContext context, MoneyStore store) {
  // A trial never sends the ledger anywhere, and this page reads it from the
  // server. So in a trial it is not a broken feature, it is a door to an
  // account, and it says so before anything is typed.
  if (store.trial) {
    final MoneyScope scope = MoneyScope.of(context);
    return showTrialServerNotice(
      context,
      store: store,
      p: scope.palette,
      t: scope.strings,
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => AssistantPage(store: store),
    ),
  );
}

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, required this.store});
  final MoneyStore store;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

/// One thing said in the conversation, with the entry it created when it made
/// one. `undone` keeps the line on screen after he takes it back: a line that
/// vanished would leave him unsure whether it had been there at all.
class _Said {
  _Said({required this.fromUser, required this.text});
  final bool fromUser;

  /// What this bubble says. Written once when it is made, and rewritten only
  /// when the app has something truer to say than the model did: a refusal, or
  /// a confirmation printed after the row exists.
  String text;
  String entryId = '';
  String entryLine = '';
  bool undone = false;

  Map<String, Object?> toJson() => <String, Object?>{
    'u': fromUser,
    't': text,
    'id': entryId,
    'line': entryLine,
    'done': undone,
  };

  static _Said? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String text = raw['t'] is String ? raw['t'] as String : '';
    if (text.isEmpty) return null;
    final _Said said = _Said(fromUser: raw['u'] == true, text: text);
    said.entryId = raw['id'] is String ? raw['id'] as String : '';
    said.entryLine = raw['line'] is String ? raw['line'] as String : '';
    said.undone = raw['done'] == true;
    return said;
  }
}

class _AssistantPageState extends State<AssistantPage> {
  final List<_Said> _said = <_Said>[];
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final Assistant _assistant = const Assistant();
  bool _busy = false;
  String _problem = '';

  /// The conversation, kept on the phone and nowhere else. He opens the
  /// assistant and it is where he left it; nothing about it goes to the server,
  /// because a chat about his ledger is not worth a second copy of his ledger
  /// living somewhere else.
  static const String _key = 'moneyday.assistant.chat.v1';

  MoneyStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final Object? parsed = jsonDecode(raw);
      if (parsed is! List) return;
      final List<_Said> kept = <_Said>[
        for (final Object? item in parsed)
          if (_Said.fromJson(item) case final _Said said) said,
      ];
      if (!mounted || kept.isEmpty) return;
      setState(() => _said.addAll(kept));
      _scrollDown();
    } catch (_) {
      // A transcript that cannot be read is dropped, not fatal.
    }
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(<Map<String, Object?>>[for (final _Said s in _said) s.toJson()]),
      );
    } catch (_) {}
  }

  /// Clearing is one tap and no dialog: the conversation is his, it is only
  /// words on his own phone, and there is nothing to confirm.
  Future<void> _clear() async {
    setState(() {
      _said.clear();
      _problem = '';
    });
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }

  /// True when a sentence claims an entry was recorded. The server refuses to
  /// send one without an action, and this is the second fence: the app never
  /// prints a claim it did not carry out.
  bool _claimsWrite(String text) => RegExp(
    r'(سجلت|تم التسجيل|اتسجل|recorded|saved|added it|logged it)',
    caseSensitive: false,
  ).hasMatch(text);

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _token =>
      Supabase.instance.client.auth.currentSession?.accessToken ?? '';

  bool get _ar => store.uiLang == 'ar';

  String _t(String en, String ar) => _ar ? ar : en;

  Future<void> _send() async {
    final String text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final String token = _token;
    if (token.isEmpty) {
      setState(() => _problem = _t('Sign in first.', 'سجّل الدخول الأول.'));
      return;
    }
    setState(() {
      _busy = true;
      _problem = '';
      _said.add(_Said(fromUser: true, text: text));
      _input.clear();
    });
    _scrollDown();

    // The server keeps no history, so the last few turns travel with each ask.
    final List<AssistantTurn> turns = <AssistantTurn>[
      for (final _Said s in _said)
        AssistantTurn(s.fromUser ? 'user' : 'assistant', s.text),
    ];
    final AssistantAnswer answer = await _assistant.ask(
      token: token,
      turns: turns,
      lang: store.uiLang,
    );
    if (!mounted) return;

    if (!answer.ok) {
      setState(() {
        _busy = false;
        // The app's words, in the app's language.
        _problem = switch (answer.problem) {
          'signedout' => _t('Your session ended. Sign in again.', 'الجلسة انتهت. سجّل الدخول تاني.'),
          'cap' => _t(
            'You have reached today\'s limit. Try again tomorrow.',
            'وصلت لحد رسايل النهارده. جرّب تاني بكره.',
          ),
          'offline' => _t('No connection. Try again.', 'مفيش اتصال. جرّب تاني.'),
          _ => _t('The assistant is not answering.', 'المساعد مش راد دلوقتي.'),
        };
      });
      return;
    }

    final AssistantAction? action = answer.action;
    String reply = answer.reply;
    if (action == null && _claimsWrite(reply)) {
      reply = _t(
        'That was not recorded. Say the amount and what it was for again.',
        'الحاجة دي ما اتسجلتش. قول المبلغ واللي اتصرف عليه تاني.',
      );
    }
    final _Said said = _Said(fromUser: false, text: reply);
    if (action != null) {
      // The write happens here, once, through the store. The line below is what
      // he sees of it, and the only thing he needs to undo it.
      final Entry entry = Entry(
        id: store.nextEntryId(),
        date: action.date.isEmpty ? _today() : action.date,
        amount: action.amount,
        type: action.type,
        accountId: action.accountId,
        categoryId: action.categoryId,
        merchant: action.merchant,
        description: '',
        month: periodKeyOfDate(
          action.date.isEmpty ? _today() : action.date,
          store.data.settings.monthStart,
        ),
        time: _now(),
        // Empty, not 'assistant': the entries table's own check allows only ''
        // and 'sms', and the row map turns anything else into 'sms' - which
        // would make a row he asked for look like one the message reader wrote.
        source: '',
      );
      final bool wrote = await store.upsertEntry(entry);
      if (!mounted) return;
      if (wrote) {
        said.entryId = entry.id;
        said.entryLine = _entryLine(action);
        // The sentence is the app's, not the model's: it is printed after the
        // row exists, so it cannot say "recorded" over nothing.
        said.text = _t('Recorded.', 'تم التسجيل.');
      } else {
        // The model's sentence is dropped when the write it describes did not
        // happen. A refusal is the only thing on this bubble.
        said.text = store.lastRefusal.isEmpty
            ? _t('Could not record it.', 'معرفتش أسجّلها.')
            : store.lastRefusal;
      }
    }

    setState(() {
      _busy = false;
      _said.add(said);
    });
    await _save();
    _scrollDown();
  }

  String _entryLine(AssistantAction a) {
    final String amount = localizeDigits(formatMoney(a.amount));
    final String kind = a.type == 'in' ? _t('in', 'دخل') : _t('out', 'مصروف');
    // A missing category is said out loud. The assistant only files an entry
    // under a category the sentence itself named, so "no category" is a real
    // answer and not a failure: it is the gap he can fill in two taps, and it
    // is worth more than a confident wrong one.
    final String category = a.categoryName.isEmpty
        ? _t('no category', 'من غير فئة')
        : a.categoryName;
    return '$kind $amount · $category · ${a.accountName}';
  }

  Future<void> _undo(_Said said) async {
    if (said.entryId.isEmpty || said.undone) return;
    await store.deleteEntry(said.entryId);
    if (!mounted) return;
    setState(() => said.undone = true);
    await _save();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  static String _today() {
    final DateTime n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  static String _now() {
    final DateTime n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext ctx, Widget? _) {
        final Palette p = store.lightTheme ? Palette.light : Palette.dark;
        final MoneyStrings strings = MoneyStrings(store.uiLang);
        return Directionality(
          textDirection: strings.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CanvasBackground(
              spec: p.canvasSpec,
              child: MoneyScope(
                palette: p,
                strings: strings,
                rtl: strings.ar,
                store: store,
                child: SafeArea(
                  child: Column(
                    children: <Widget>[
                      _header(p, strings),
                      Expanded(child: _conversation(p)),
                      if (_problem.isNotEmpty) _problemLine(p),
                      _composer(p),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(Palette p, MoneyStrings t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 10, Space.page, 6),
      child: Row(
        children: <Widget>[
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: p.ink2),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              _t('Assistant', 'المساعد'),
              style: MoneyText.base(p, size: 17, w: FontWeight.w700, color: p.ink),
            ),
          ),
          if (_said.isNotEmpty)
            IconButton(
              tooltip: _t('Clear the conversation', 'امسح الكلام'),
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: p.ink2),
              onPressed: _clear,
            ),
        ],
      ),
    );
  }

  Widget _conversation(Palette p) {
    if (_said.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Text(
            // Both halves of this line come from the app's own language: the
            // example sentence used to be Arabic inside an English screen,
            // which is the first thing anyone sees when they open this.
            _t(
              'Ask about your own money, or tell me to record something.\n'
              'For example: record 50 for transport',
              'اسألني عن فلوسك، أو قولي أسجّل حاجة.\n'
              'مثال: سجل مصروف ٥٠ جنيه مواصلات',
            ),
            textAlign: TextAlign.center,
            style: MoneyText.base(p, size: 13.5, color: p.ink3, height: 1.7),
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(Space.page, 8, Space.page, 12),
      itemCount: _said.length,
      itemBuilder: (BuildContext c, int i) => _bubble(p, _said[i]),
    );
  }

  Widget _bubble(Palette p, _Said s) {
    final bool mine = s.fromUser;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: mine ? p.sheet : p.surface,
          borderRadius: BorderRadius.circular(Radii.panel),
          border: Border.all(color: p.ring),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              s.text,
              style: MoneyText.base(p, size: 13.5, color: p.ink, height: 1.6),
            ),
            if (s.entryLine.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.check_circle_outline_rounded, size: 15, color: kAccent),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      s.entryLine,
                      style: MoneyText.base(p, size: 12.5, color: p.ink2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: s.undone ? null : () => _undo(s),
                    child: Text(
                      s.undone ? _t('undone', 'اتلغت') : _t('Undo', 'تراجع'),
                      style: MoneyText.base(p, size: 12.5, w: FontWeight.w600, color: kAccent),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _problemLine(Palette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 6),
      child: Text(
        _problem,
        style: MoneyText.base(p, size: 12.5, color: p.ink2, height: 1.5),
      ),
    );
  }

  Widget _composer(Palette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 6, Space.page, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _input,
              enabled: !_busy,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: MoneyText.base(p, size: 13.5, color: p.ink),
              decoration: InputDecoration(
                hintText: _t('Write here…', 'اكتب هنا…'),
                hintStyle: MoneyText.base(p, size: 13.5, color: p.ink3),
                filled: true,
                fillColor: p.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Radii.panel),
                  borderSide: BorderSide(color: p.ring),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Radii.panel),
                  borderSide: BorderSide(color: p.ring),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _busy ? null : _send,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.send_rounded, color: kAccent),
          ),
        ],
      ),
    );
  }
}
