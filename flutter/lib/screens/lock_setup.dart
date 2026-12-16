import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/applock.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// Sets or changes the passcode. A change asks for the current one first, so a
/// phone that is already open cannot be re-locked by someone else.
Future<void> showLockSetup(BuildContext context, {required Palette palette, required MoneyStrings strings, bool changing = false}) {
  return showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext c) => _LockSetupSheet(palette: palette, strings: strings, changing: changing),
  );
}

class _LockSetupSheet extends StatefulWidget {
  const _LockSetupSheet({required this.palette, required this.strings, required this.changing});
  final Palette palette;
  final MoneyStrings strings;
  final bool changing;

  @override
  State<_LockSetupSheet> createState() => _LockSetupSheetState();
}

class _LockSetupSheetState extends State<_LockSetupSheet> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _again = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final MoneyStrings t = widget.strings;
    if (widget.changing && !appLock.verify(_current.text.trim())) {
      setState(() => _error = t.lockWrong);
      return;
    }
    final String next = _next.text.trim();
    if (next.length != 6) {
      setState(() => _error = t.lockNeedsSix);
      return;
    }
    if (next != _again.text.trim()) {
      setState(() => _error = t.lockMismatch);
      return;
    }
    await appLock.setPasscode(next, withBio: appLock.bio);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.palette;
    final MoneyStrings t = widget.strings;
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          padding: EdgeInsets.fromLTRB(Space.page, 18, Space.page, 20 + bottomInset(context)),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(widget.changing ? t.lockChange : t.lockSetTitle,
                  style: MoneyText.base(p, size: 18, w: FontWeight.w700, height: 1.2, tracking: -0.01)),
              const SizedBox(height: 6),
              Text(t.lockSetBody, style: MoneyText.base(p, size: 12, color: p.ink3, height: 1.45, tracking: 0)),
              const SizedBox(height: 16),
              if (widget.changing) ...<Widget>[
                _field(p, t.lockCurrent, _current),
                const SizedBox(height: 12),
              ],
              _field(p, t.lockNew, _next),
              const SizedBox(height: 12),
              _field(p, t.lockAgain, _again),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(_error, style: MoneyText.base(p, size: 11.5, color: p.neg, height: 1.3, tracking: 0)),
              ],
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _save,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(14)),
                  child: Text(t.lockSave, style: MoneyText.base(p, size: 14, w: FontWeight.w700, color: Colors.white, height: 1.2, tracking: 0)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(Palette p, String label, TextEditingController c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ring)),
          child: Center(
            child: TextField(
              controller: c,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: MoneyText.base(p, size: 16, w: FontWeight.w600, height: 1.2, tracking: 6),
              decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none, counterText: ''),
            ),
          ),
        ),
      ],
    );
  }
}
