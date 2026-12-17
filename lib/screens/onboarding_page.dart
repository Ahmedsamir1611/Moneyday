import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/store.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The four things Moneyday does that other money apps do not, shown once when
/// the app is first opened.
///
/// Each page carries a piece of the real product rather than an illustration:
/// the hero with the month's figures, the month that starts on the day he
/// chooses, a message turning into an entry by itself, and a card that owes
/// money instead of holding it. The last page lands him in the entry screen,
/// so the tour ends with the thing the app is for rather than back at a menu.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.store, required this.onDone});

  final MoneyStore store;

  /// Called with true when he finished, false when he skipped. Either way the
  /// tour is not shown again on this install.
  final ValueChanged<bool> onDone;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pages = PageController();
  int _at = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final bool ar = t.ar;
    final bool last = _at == 3;

    final List<_Slide> slides = <_Slide>[
      _Slide(t.onbTitle1, t.onbBody1, _hero(p, t)),
      _Slide(t.onbTitle2, t.onbBody2, _month(p, t)),
      _Slide(t.onbTitle3, t.onbBody3, _messages(p, t)),
      _Slide(t.onbTitle4, t.onbBody4, _card(p, t)),
    ];

    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CanvasBackground(
          spec: p.canvasSpec,
          child: SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.page,
                    8,
                    Space.page,
                    0,
                  ),
                  child: Row(
                    children: <Widget>[
                      const BrandMark(),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => widget.onDone(false),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          child: Text(
                            t.onbSkip,
                            style: MoneyText.base(
                              p,
                              size: 12.5,
                              w: FontWeight.w600,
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
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: slides.length,
                    onPageChanged: (int i) => setState(() => _at = i),
                    itemBuilder: (BuildContext context, int i) => LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints box) =>
                          SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              Space.page,
                              8,
                              Space.page,
                              8,
                            ),
                            // The group sits in the middle of the page rather than
                            // hanging from the top with a hole under it.
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: box.maxHeight - 16,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  slides[i].art,
                                  const SizedBox(height: 26),
                                  Text(
                                    slides[i].title,
                                    style: MoneyText.base(
                                      p,
                                      size: 25,
                                      w: FontWeight.w800,
                                      height: 1.2,
                                      tracking: -0.02,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    slides[i].body,
                                    style: MoneyText.base(
                                      p,
                                      size: 14,
                                      w: FontWeight.w500,
                                      color: p.ink2,
                                      height: 1.5,
                                      tracking: 0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.page,
                    4,
                    Space.page,
                    12,
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          for (int i = 0; i < slides.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == _at ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == _at ? p.accentText : p.ring,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () {
                          if (last) {
                            widget.onDone(true);
                          } else {
                            _pages.nextPage(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOut,
                            );
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: kAccent,
                            borderRadius: BorderRadius.circular(Radii.control),
                          ),
                          child: Text(
                            last ? t.onbStart : t.onbNext,
                            style: MoneyText.base(
                              p,
                              size: 14,
                              w: FontWeight.w700,
                              color: Colors.white,
                              height: 1.2,
                              tracking: 0,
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
    );
  }

  /// Page one: the hero, with the month's real figures.
  Widget _hero(Palette p, MoneyStrings t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: <Color>[kAccent, kAccentSecond]),
        borderRadius: BorderRadius.circular(Radii.panel),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                t.onbLeftToSpend,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  w: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(width: 8),
              // The numbers on this card are made up for the tour, and the card
              // says so. A new account has logged nothing yet.
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  t.onbExample,
                  style: MoneyText.base(
                    p,
                    size: 9.5,
                    w: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    tracking: 0.04,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                '29,029.50',
                style: MoneyText.base(
                  p,
                  size: 34,
                  w: FontWeight.w800,
                  color: Colors.white,
                  height: 1.1,
                  tracking: -0.02,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'EGP',
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.82),
                  height: 1.1,
                  tracking: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.onbHeroFoot,
            style: MoneyText.base(
              p,
              size: 12,
              w: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.85),
              height: 1.35,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(child: _mini(p, t.income, '32,200')),
              const SizedBox(width: 10),
              Expanded(child: _mini(p, t.spent, '3,170.50')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(Palette p, String label, String value) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: MoneyText.base(
              p,
              size: 15,
              w: FontWeight.w800,
              color: Colors.white,
              height: 1.15,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: MoneyText.base(
              p,
              size: 10.5,
              w: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.78),
              height: 1.2,
              tracking: 0,
            ),
          ),
        ],
      ),
    );
  }

  /// Page two: the month he is looking at, and the day it starts on.
  Widget _month(Palette p, MoneyStrings t) {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              _round(p, Icons.chevron_left_rounded),
              Expanded(
                child: Text(
                  monthLabel('2026-12', ar: t.ar),
                  textAlign: TextAlign.center,
                  style: MoneyText.base(
                    p,
                    size: 14.5,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
              _round(p, Icons.chevron_right_rounded),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.panel),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      t.monthStartLabel,
                      style: MoneyText.base(
                        p,
                        size: 13,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                  Text(
                    t.dayOfMonth(25),
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w800,
                      color: p.accentText,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                t.onbMonthRange,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w500,
                  color: p.ink3,
                  height: 1.3,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _round(Palette p, IconData icon) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface2,
        shape: BoxShape.circle,
        border: Border.all(color: p.ring),
      ),
      child: Icon(icon, size: 17, color: p.ink2),
    );
  }

  /// Page three: a bank message becoming an entry, which is the whole point of
  /// the automation.
  Widget _messages(Palette p, MoneyStrings t) {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.sms_rounded, size: 16, color: p.ink3),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t.onbSms,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    w: FontWeight.w500,
                    color: p.ink2,
                    height: 1.35,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Icon(Icons.south_rounded, size: 18, color: p.accentText),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.ring),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.check_circle_rounded, size: 16, color: p.pos),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      t.onbEntryTitle,
                      style: MoneyText.base(
                        p,
                        size: 13,
                        w: FontWeight.w700,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.onbEntrySub,
                      style: MoneyText.base(
                        p,
                        size: 11,
                        w: FontWeight.w500,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '-486.50',
                textDirection: TextDirection.ltr,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Page four: a card that owes money rather than holding it.
  Widget _card(Palette p, MoneyStrings t) {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: <Color>[kAccent, kAccentSecond]),
            borderRadius: BorderRadius.circular(Radii.panel),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                t.cardDue,
                style: MoneyText.base(
                  p,
                  size: 12,
                  w: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    '1,390',
                    style: MoneyText.base(
                      p,
                      size: 30,
                      w: FontWeight.w800,
                      color: Colors.white,
                      height: 1.1,
                      tracking: -0.02,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'EGP',
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.82),
                      height: 1.1,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t.cardDueOn(shortDate('2027-01-27', ar: t.ar)),
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  w: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.85),
                  height: 1.3,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(child: _tile(p, '1,890', t.spent, p.ink)),
            const SizedBox(width: 10),
            Expanded(child: _tile(p, '18,610', t.cardAvailable, p.accentText)),
          ],
        ),
      ],
    );
  }

  Widget _tile(Palette p, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: MoneyText.base(
              p,
              size: 16,
              w: FontWeight.w800,
              color: color,
              height: 1.15,
              tracking: -0.01,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: MoneyText.base(
              p,
              size: 10.5,
              w: FontWeight.w600,
              color: p.ink3,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _Slide {
  const _Slide(this.title, this.body, this.art);
  final String title;
  final String body;
  final Widget art;
}
