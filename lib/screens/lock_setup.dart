import 'package:flutter/material.dart';

import '../data/applock.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'passcode.dart';

/// Sets or changes the passcode, as a passcode is actually entered: six dots
/// and a number pad on one screen, then the same screen again to confirm.
///
/// Nothing is typed into a field, no digit is ever shown, and a mistake is
/// answered where it happened instead of closing the sheet and starting over.
Future<void> showLockSetup(
  BuildContext context, {
  required Palette palette,
  required MoneyStrings strings,
  bool changing = false,
  String review = '',
}) {
  return showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    backgroundColor: Colors.transparent,
    builder: (BuildContext c) => _LockSetupSheet(
      palette: palette,
      strings: strings,
      changing: changing,
      review: review,
    ),
  );
}

enum _Step { current, choose, confirm }

class _LockSetupSheet extends StatefulWidget {
  const _LockSetupSheet({
    required this.palette,
    required this.strings,
    required this.changing,
    this.review = '',
  });
  final Palette palette;
  final MoneyStrings strings;
  final bool changing;

  /// Review hook: 'confirm' or 'mismatch' walks the same handlers the keypad
  /// calls, so a capture can show the second entry without a working click.
  final String review;

  @override
  State<_LockSetupSheet> createState() => _LockSetupSheetState();
}

class _LockSetupSheetState extends State<_LockSetupSheet> {
  late _Step _step = widget.changing ? _Step.current : _Step.choose;
  String _code = '';
  String _first = '';
  String _error = '';
  int _shake = 0;

  @override
  void initState() {
    super.initState();
    final String asked = widget.review;
    if (asked == 'confirm' || asked == 'mismatch') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final String d in '123456'.split('')) {
          _digit(d);
        }
        if (asked == 'mismatch') {
          for (final String d in '654321'.split('')) {
            _digit(d);
          }
        }
      });
    }
  }

  void _digit(String d) {
    if (_code.length >= 6) return;
    setState(() {
      _code += d;
      if (_error.isNotEmpty) _error = '';
    });
    if (_code.length == 6) _complete();
  }

  void _delete() {
    if (_code.isEmpty) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  void _fail(String message, {bool restart = false}) {
    setState(() {
      _error = message;
      _code = '';
      _shake++;
      if (restart) _first = '';
    });
  }

  void _complete() {
    final MoneyStrings t = widget.strings;
    switch (_step) {
      case _Step.current:
        if (!appLock.verify(_code)) {
          _fail(t.lockWrong);
          return;
        }
        setState(() {
          _step = _Step.choose;
          _code = '';
        });
      case _Step.choose:
        setState(() {
          _first = _code;
          _code = '';
          _step = _Step.confirm;
        });
      case _Step.confirm:
        if (_code != _first) {
          // Both entries are cleared and he starts again on this screen: the
          // sheet stays open, because leaving him at Settings would be a
          // punishment for a typo.
          setState(() {
            _step = _Step.choose;
          });
          _fail(t.lockMismatch);
          return;
        }
        appLock.setPasscode(_code, withBio: appLock.bio).then((_) {
          if (mounted) Navigator.of(context).pop();
        });
    }
  }

  String get _title {
    switch (_step) {
      case _Step.current:
        return widget.strings.lockCurrent;
      case _Step.choose:
        return widget.changing
            ? widget.strings.lockChange
            : widget.strings.lockSetTitle;
      case _Step.confirm:
        return widget.strings.lockConfirmTitle;
    }
  }

  String get _body {
    switch (_step) {
      case _Step.current:
        return widget.strings.lockCurrentBody;
      case _Step.choose:
        return widget.strings.lockSetBody;
      case _Step.confirm:
        return widget.strings.lockConfirmBody;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.palette;
    final MoneyStrings t = widget.strings;
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          10,
          Space.page,
          14 + bottomInset(context),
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
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _title,
                    style: MoneyText.base(
                      p,
                      size: 18,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.surface2,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.ring),
                    ),
                    child: Icon(Icons.close_rounded, size: 17, color: p.ink2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _body,
              style: MoneyText.base(
                p,
                size: 12,
                color: p.ink3,
                height: 1.45,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 18),
            PasscodeEntry(
              p: p,
              t: t,
              filled: _code.length,
              onDigit: _digit,
              onDelete: _delete,
              note: _error.isNotEmpty
                  ? _error
                  : (_step == _Step.confirm
                        ? t.lockConfirmNote
                        : t.lockDigitsNote),
              bad: _error.isNotEmpty,
              shake: _shake,
            ),
          ],
        ),
      ),
    );
  }
}
