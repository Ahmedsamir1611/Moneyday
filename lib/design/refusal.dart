/// A refusal, said once, in the middle of the screen.
///
/// A save the app or the server refuses is the answer to the tap he just made,
/// not a hint under a field: it arrives as a popup with the reason in full and
/// one button. The page behind it is untouched, so nothing he typed is lost by
/// reading why the save did not happen.
library;

import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import 'motion.dart';
import 'theme.dart';
import 'tokens.dart';

/// Shows the refusal and completes when it is closed.
///
/// A refusal that can be tried again - the network was not there, the account
/// had not answered - carries the try again button, and the answer is whether
/// he asked for it. A refusal the server itself gave carries none: the same
/// row sent again is refused the same way, and a button that cannot work is
/// worse than no button.
Future<bool> showRefusal(
  BuildContext context, {
  required Palette p,
  required MoneyStrings t,
  required String reason,
  bool offerRetry = false,
}) async {
  final bool? again = await Navigator.of(context).push<bool>(
    _RefusalRoute(
      builder: (BuildContext ctx) => _RefusalCard(
        p: p,
        t: t,
        reason: reason,
        offerRetry: offerRetry,
      ),
    ),
  );
  return again ?? false;
}

/// The route, so the popup enters with the app's own motion and leaves a little
/// faster. Nothing waits on it: the state behind has already been decided.
class _RefusalRoute extends PopupRoute<bool> {
  _RefusalRoute({required this.builder});

  final WidgetBuilder builder;

  @override
  Duration get transitionDuration => kDialogIn;

  @override
  Duration get reverseTransitionDuration => kDialogOut;

  @override
  bool get barrierDismissible => true;

  @override
  Color get barrierColor => const Color(0x8C000000);

  @override
  String? get barrierLabel => null;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final Animation<double> eased = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    // Fade and a small scale, from 0.96: the same weight as the app's sheets,
    // short enough that the answer is on screen before he lifts his finger.
    return FadeTransition(
      opacity: eased,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1).animate(eased),
        child: child,
      ),
    );
  }
}

class _RefusalCard extends StatelessWidget {
  const _RefusalCard({
    required this.p,
    required this.t,
    required this.reason,
    this.offerRetry = false,
  });

  final Palette p;
  final MoneyStrings t;
  final String reason;
  final bool offerRetry;

  @override
  Widget build(BuildContext context) {
    final bool ar = t.ar;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 340),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              decoration: BoxDecoration(
                color: p.sheet,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.ring),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.neg.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.priority_high_rounded,
                          size: 17,
                          color: p.neg,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t.refusalTitle,
                          style: MoneyText.base(
                            p,
                            size: 16,
                            w: FontWeight.w700,
                            height: 1.25,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    reason,
                    style: MoneyText.base(
                      p,
                      size: 13.5,
                      w: FontWeight.w500,
                      color: p.ink2,
                      height: 1.45,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      if (offerRetry) ...<Widget>[
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(false),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            child: Text(
                              t.refusalOk,
                              style: MoneyText.base(
                                p,
                                size: 14,
                                w: FontWeight.w600,
                                height: 1.2,
                                tracking: 0,
                                color: p.ink2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(offerRetry),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: kAccent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            offerRetry ? t.retry : t.refusalOk,
                            style: MoneyText.base(
                              p,
                              size: 14,
                              w: FontWeight.w700,
                              height: 1.2,
                              tracking: 0,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
