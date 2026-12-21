/// Picking a time the way the current Material design does it: two wheels of
/// numbers that scroll under the thumb, with the period beside them.
///
/// The framework still ships the dial and the typed field, both of which
/// Material has moved past, so this is drawn here rather than themed: a sheet
/// in the app's own surfaces, an hour wheel, a minute wheel, a period control,
/// and a band marking the row that is chosen. Numbers are Latin digits in both
/// languages, like every other figure in the app.
library;

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

Future<TimeOfDay?> showScrollTimePicker(
  BuildContext context, {
  required Palette p,
  required MoneyStrings t,
  required TimeOfDay initial,
}) {
  return showModalBottomSheet<TimeOfDay>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (BuildContext c) => _ScrollTimeSheet(p: p, t: t, initial: initial),
  );
}

class _ScrollTimeSheet extends StatefulWidget {
  const _ScrollTimeSheet({
    required this.p,
    required this.t,
    required this.initial,
  });

  final Palette p;
  final MoneyStrings t;
  final TimeOfDay initial;

  @override
  State<_ScrollTimeSheet> createState() => _ScrollTimeSheetState();
}

class _ScrollTimeSheetState extends State<_ScrollTimeSheet> {
  static const double _rowHeight = 56;
  static const double _wheelHeight = 56 * 5;

  late int _hour = widget.initial.hour % 12 == 0
      ? 12
      : widget.initial.hour % 12;
  late int _minute = widget.initial.minute;
  late bool _pm = widget.initial.hour >= 12;

  late final FixedExtentScrollController _hourCtl = FixedExtentScrollController(
    initialItem: _hour - 1,
  );
  late final FixedExtentScrollController _minuteCtl =
      FixedExtentScrollController(initialItem: _minute);

  @override
  void dispose() {
    _hourCtl.dispose();
    _minuteCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = t.ar;

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        decoration: BoxDecoration(
          color: p.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: p.ring),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          18 + MediaQuery.of(context).viewPadding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: p.ring,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              t.timeLabel,
              style: MoneyText.base(
                p,
                size: 18,
                w: FontWeight.w700,
                height: 1.2,
                tracking: -0.01,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                // The band belongs to the wheels only, so the period control
                // sits beside it rather than on top of it.
                SizedBox(
                  height: _wheelHeight,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Container(
                        height: _rowHeight,
                        width: 84 * 2 + 26,
                        decoration: BoxDecoration(
                          color: p.accentWash,
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _wheel(
                            p: p,
                            controller: _hourCtl,
                            count: 12,
                            label: (int i) => formatCount(i + 1),
                            onChanged: (int i) => setState(() => _hour = i + 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              ':',
                              style: MoneyText.base(
                                p,
                                size: 30,
                                w: FontWeight.w600,
                                color: p.ink3,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ),
                          _wheel(
                            p: p,
                            controller: _minuteCtl,
                            count: 60,
                            label: (int i) =>
                                localizeDigits(i.toString().padLeft(2, '0')),
                            onChanged: (int i) => setState(() => _minute = i),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                _period(p, ar),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.ring),
                      ),
                      child: Text(
                        t.cancel,
                        style: MoneyText.base(
                          p,
                          size: 15,
                          w: FontWeight.w600,
                          color: p.ink2,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(_value()),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        t.save,
                        style: MoneyText.base(
                          p,
                          size: 15,
                          w: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  TimeOfDay _value() =>
      TimeOfDay(hour: _pm ? (_hour % 12) + 12 : _hour % 12, minute: _minute);

  Widget _wheel({
    required Palette p,
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
  }) {
    return SizedBox(
      width: 84,
      height: _wheelHeight,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: _rowHeight,
        physics: const FixedExtentScrollPhysics(),
        diameterRatio: 1.8,
        perspective: 0.002,
        overAndUnderCenterOpacity: 0.55,
        useMagnifier: true,
        magnification: 1.0,
        onSelectedItemChanged: onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder: (BuildContext c, int i) {
            final bool chosen = controller.hasClients
                ? controller.selectedItem == i
                : (count == 12 ? _hour - 1 == i : _minute == i);
            return Center(
              child: Text(
                label(i),
                style: MoneyText.base(
                  p,
                  size: chosen ? 34 : 26,
                  w: chosen ? FontWeight.w700 : FontWeight.w500,
                  color: chosen ? p.accentText : p.ink2,
                  height: 1.1,
                  tracking: -0.02,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _period(Palette p, bool ar) {
    Widget chip(bool pm) {
      final bool on = _pm == pm;
      return GestureDetector(
        onTap: () => setState(() => _pm = pm),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 38,
          width: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? p.accentWash : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? p.accentLine : p.ring),
          ),
          child: Text(
            ar ? (pm ? 'م' : 'ص') : (pm ? 'PM' : 'AM'),
            style: MoneyText.base(
              p,
              size: 13,
              w: FontWeight.w700,
              color: on ? p.accentText : p.ink3,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[chip(false), const SizedBox(height: 6), chip(true)],
    );
  }
}
