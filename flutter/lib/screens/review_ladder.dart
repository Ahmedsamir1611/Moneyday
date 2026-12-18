import 'package:flutter/material.dart';

import '../design/theme.dart';
import '../design/tokens.dart';

/// Review only: the three strings that have been misread at small sizes, set
/// at a ladder of sizes in the app's own face, weights and colours.
///
/// The point is to find the size at which each one stops being ambiguous to a
/// reader who is not looking for the answer, and from that to name a floor for
/// Arabic small type. It draws nothing the app does not already draw; it just
/// puts the sizes side by side on one canvas.
class ReviewLadder extends StatelessWidget {
  const ReviewLadder({super.key});

  static const List<double> _sizes = <double>[
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    18,
    20,
  ];

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.dark;
    final List<Widget> rows = <Widget>[];
    for (final double s in _sizes) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${s.toStringAsFixed(0)} pt',
                style: MoneyText.base(
                  p,
                  size: 9,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 2),
              // The Bills header: bold, ink.
              Text(
                'الفواتير',
                style: MoneyText.base(
                  p,
                  size: s,
                  w: FontWeight.w700,
                  color: p.ink,
                  height: 1.3,
                  tracking: 0,
                ),
              ),
              // The Home section title: semibold.
              Text(
                'فلوسك راحت فين',
                style: MoneyText.base(
                  p,
                  size: s,
                  w: FontWeight.w600,
                  color: p.ink,
                  height: 1.3,
                  tracking: 0,
                ),
              ),
              // The entry hint: medium, ink2.
              Text(
                'دوس على المبلغ تفتح الآلة الحاسبة',
                style: MoneyText.base(
                  p,
                  size: s,
                  w: FontWeight.w500,
                  color: p.ink2,
                  height: 1.4,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            ),
          ),
        ),
      ),
    );
  }
}
