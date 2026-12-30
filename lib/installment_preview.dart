/// A render harness for the installment screens, and nothing else.
///
/// The real widgets, sample plans, and a banner saying the numbers are made up.
/// Nothing in the app imports this file.
library;

import 'package:flutter/material.dart';

import 'data/format.dart';
import 'data/installment.dart';
import 'design/tokens.dart';
import 'i18n/strings.dart';
import 'screens/installment_ui.dart';

Installment _phonePlan() => const Installment(
      id: 'p1',
      name: 'iPhone 17 · اتصالات',
      total: 48000,
      count: 12,
      firstMonth: '2026-10',
      dueDay: 5,
      paidMonths: <String>['2026-10', '2026-11', '2026-12'],
    );

Installment _fridgePlan() => const Installment(
      id: 'p2',
      name: 'Fridge · B.TECH',
      total: 21600,
      count: 6,
      firstMonth: '2026-08',
      dueDay: 20,
      paidMonths: <String>['2026-08', '2026-09', '2026-10', '2026-11', '2026-12'],
    );

void main() {
  final bool dark = Uri.base.queryParameters['theme'] == 'dark';
  final String view = Uri.base.queryParameters['view'] ?? 'list';
  runApp(_Preview(dark: dark, sheet: view == 'sheet'));
}

class _Preview extends StatelessWidget {
  const _Preview({required this.dark, required this.sheet});
  final bool dark;
  final bool sheet;

  @override
  Widget build(BuildContext context) {
    final Palette p = dark ? Palette.dark : Palette.light;
    final MoneyStrings t = const MoneyStrings('en');
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: dark ? const Color(0xFF000000) : const Color(0xFFEDEFF5),
        child: Center(
          child: Material(
            color: p.canvas,
            child: SizedBox(
              width: 364,
              height: 900,
              child: Column(
                children: <Widget>[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF2A1F00) : const Color(0xFFFFF4D6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'PREVIEW — SAMPLE PLANS, NOT HIS DATA',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w700,
                        color: dark ? const Color(0xFFFFD666) : const Color(0xFF6B4E00),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      children: <Widget>[
                        _list(p, t),
                        if (sheet)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.55),
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: p.sheet,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(28),
                                    ),
                                  ),
                                  child: InstallmentSheetBody(
                                    p: p,
                                    t: t,
                                    initialName: 'Laptop · Raya',
                                    initialTotal: 36000,
                                    initialCount: 12,
                                    initialFirstMonth: '2027-01',
                                  ),
                                ),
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
      ),
    );
  }

  Widget _list(Palette p, MoneyStrings t) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              t.installments,
              style: TextStyle(color: p.ink, fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: kAccent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    t.installmentNew,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '2 ${t.installments} · ${t.installmentRemaining}: '
          '${formatMoney(_phonePlan().remaining + _fridgePlan().remaining)} EGP',
          style: TextStyle(color: p.ink3, fontSize: 12),
        ),
        const SizedBox(height: 16),
        InstallmentCard(p: p, t: t, plan: _phonePlan()),
        const SizedBox(height: 12),
        InstallmentCard(p: p, t: t, plan: _fridgePlan()),
      ],
    );
  }
}
