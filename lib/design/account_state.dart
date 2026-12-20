/// What a screen shows while the account has not answered yet.
///
/// The tester opened the app and read "No accounts yet" for a moment before his
/// account arrived. Nothing was wrong with the data: the first frame was drawn
/// before the read came back, and an empty list drawn too early is the app
/// saying he has nothing. These two widgets are the honest version of that
/// moment - a shape where the content will be, and a sentence with a retry when
/// the read did not finish.
library;

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../i18n/strings.dart';
import 'theme.dart';
import 'tokens.dart';

/// True while a screen must not draw its empty state.
bool accountPending(MoneyStore store) =>
    store.accountLoading || store.accountLoadError.isNotEmpty;

/// The card that stands in for content the account has not answered for yet.
class AccountPending extends StatelessWidget {
  const AccountPending({
    super.key,
    required this.store,
    required this.p,
    required this.t,
  });

  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;

  @override
  Widget build(BuildContext context) {
    final bool failed = store.accountLoadError.isNotEmpty;
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.page, 2, Space.page, 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: failed
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.cloud_off_rounded, size: 18, color: p.neg),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        t.loadFailedTitle,
                        style: MoneyText.base(
                          p,
                          size: 14.5,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  store.accountLoadError,
                  style: MoneyText.base(
                    p,
                    size: 12,
                    w: FontWeight.w500,
                    color: p.ink2,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () => store.reloadAccount(),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      t.retry,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        w: FontWeight.w700,
                        height: 1.2,
                        tracking: 0,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : _Skeleton(p: p, t: t),
    );
  }
}

/// Three quiet bars where the numbers will be. No spinner in the middle of an
/// empty page: the shape of what is coming is the message.
class _Skeleton extends StatefulWidget {
  const _Skeleton({required this.p, required this.t});
  final Palette p;
  final MoneyStrings t;

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    return Semantics(
      label: widget.t.loading,
      child: AnimatedBuilder(
        animation: _c,
        builder: (BuildContext ctx, Widget? _) {
          final double o = 0.35 + 0.35 * _c.value;
          Widget bar(double w, double h) => Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: p.ink3.withValues(alpha: o),
              borderRadius: BorderRadius.circular(6),
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              bar(120, 13),
              const SizedBox(height: 12),
              bar(190, 24),
              const SizedBox(height: 12),
              bar(90, 11),
            ],
          );
        },
      ),
    );
  }
}
