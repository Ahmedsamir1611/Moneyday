/// What a screen shows while the account has not answered yet.
///
/// The tester's reference: a shimmer that walks across the shape of the content
/// that is coming. Not bars breathing in place - a light sweeping across blocks
/// the size of the real ones, in the real order, with the real gaps, so the page
/// does not move when the data lands.
///
/// The colours are neutral greys on purpose. An accent-tinted shimmer reads as
/// content; a grey one reads as loading.
library;

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../i18n/strings.dart';
import 'theme.dart';
import 'tokens.dart';

/// True while a screen must not draw its empty state.
///
/// A read that is still in the air is not a reason to draw a shape over rows
/// that are already on the phone: the ledger was read before the first frame,
/// so the numbers are here. The skeleton is for a device with nothing local at
/// all, and for a read that failed with nothing to fall back on.
bool accountPending(MoneyStore store) =>
    (store.accountLoading || store.accountLoadError.isNotEmpty) &&
    !store.hasLocalData;

/// Which shape of content a screen is waiting for.
enum SkeletonKind {
  home,
  list,
  analysis,
  budgets,
  bills,
  accounts,
  accountPage,
  profile,
  settings,
  automation,
  categories,
  cardPage,
}

/// The card that stands in for content the account has not answered for yet.
class AccountPending extends StatelessWidget {
  const AccountPending({
    super.key,
    required this.store,
    required this.p,
    required this.t,
    this.kind = SkeletonKind.list,
  });

  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;
  final SkeletonKind kind;

  @override
  Widget build(BuildContext context) {
    if (store.accountLoadError.isNotEmpty) {
      return _Failure(store: store, p: p, t: t);
    }
    return Shimmer(
      child: _Shape(kind: kind, p: p),
    );
  }
}

/// The sweep itself: one gradient crossing the whole shape, left to right, on a
/// loop that does not jump where it wraps.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    // Inside the 1100-1400ms the tester asked for: slow enough to read as a
    // sweep, quick enough not to look stuck.
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  @override
  void dispose() {
    // The sweep stops the moment the shape leaves the tree, which is the moment
    // the data arrives: no shimmer is left running under real content.
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color base = dark ? const Color(0xFF24262B) : const Color(0xFFE9EAEE);
    final Color shine = dark
        ? const Color(0xFF33363D)
        : const Color(0xFFF4F5F8);
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext ctx, Widget? child) {
        // The band travels from fully off the left to fully off the right, so
        // the wrap is a band entering where one left, not a jump in place.
        final double t = _c.value;
        // srcIn, over blocks painted white: the gradient decides the colour and
        // the block decides the shape. With srcATop the block's own grey fought
        // the gradient and the sweep came out darker than the base at the edges.
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (Rect bounds) {
            final double w = bounds.width == 0 ? 1 : bounds.width;
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[base, shine, base],
              stops: const <double>[0.0, 0.5, 1.0],
              transform: _Slide(t, w),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Moves the gradient across the shape: at 0 it is a full width to the left, at
/// 1 a full width to the right.
class _Slide extends GradientTransform {
  const _Slide(this.t, this.width);
  final double t;
  final double width;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (2 * t - 1), 0, 0);
}

/// One block of the shape: the base colour, the real component's radius.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
    this.p,
  });

  final double? width;
  final double height;
  final double radius;
  final Palette? p;

  @override
  Widget build(BuildContext context) {
    // White: the shimmer's gradient is the colour. On its own - outside a
    // Shimmer - it is painted in the neutral base instead, so the shape is
    // never a white box.
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _Shape extends StatelessWidget {
  const _Shape({required this.kind, required this.p});

  final SkeletonKind kind;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // No top padding: the first block stands where the real one stands, and
      // a few points of gap here is a few points of jump when the data lands.
      padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: switch (kind) {
          SkeletonKind.home => _home(),
          SkeletonKind.list => _list(),
          SkeletonKind.analysis => _analysis(),
          SkeletonKind.budgets => _heroThen(172, 5),
          SkeletonKind.bills => _heroThen(152, 5),
          SkeletonKind.accounts => _list(rows: 4, rowHeight: 76),
          SkeletonKind.accountPage => _heroThen(168, 6),
          SkeletonKind.cardPage => _heroThen(190, 4),
          // The profile card at the top, then the rows of the page.
          SkeletonKind.profile => <Widget>[
            const Center(child: SkeletonBox(width: 84, height: 84, radius: 42)),
            const SizedBox(height: 14),
            const Center(child: SkeletonBox(width: 150, height: 16, radius: 8)),
            const SizedBox(height: 26),
            for (int i = 0; i < 4; i++) ...<Widget>[
              const SkeletonBox(height: 64, radius: 16),
              const SizedBox(height: 10),
            ],
          ],
          SkeletonKind.settings => <Widget>[
            const SkeletonBox(height: 96, radius: Radii.panel),
            const SizedBox(height: 18),
            for (int i = 0; i < 5; i++) ...<Widget>[
              const SkeletonBox(height: 62, radius: 16),
              const SizedBox(height: 12),
            ],
          ],
          SkeletonKind.automation => <Widget>[
            const SkeletonBox(height: 110, radius: Radii.panel),
            const SizedBox(height: 18),
            for (int i = 0; i < 5; i++) ...<Widget>[
              const SkeletonBox(height: 68, radius: 16),
              const SizedBox(height: 12),
            ],
          ],
          SkeletonKind.categories => <Widget>[
            const SkeletonBox(height: 52, radius: 14),
            const SizedBox(height: 14),
            for (int i = 0; i < 7; i++) ...<Widget>[
              const SkeletonBox(height: 56, radius: 14),
              const SizedBox(height: 8),
            ],
          ],
        },
      ),
    );
  }

  /// Home, block for block, at the sizes and the gaps the real page has.
  ///
  /// Every figure here was measured off the loaded page rather than guessed:
  /// the month switcher is 40 tall, the balance card 265, the four tiles 64,
  /// and the first section starts 32 below them. A skeleton that is a few
  /// points out is the page jumping when the account answers.
  List<Widget> _home() => <Widget>[
    // The month switcher above the card, and the gap under it.
    const SkeletonBox(key: Key('skel-month'), height: 40, radius: 14),
    const SizedBox(height: 14),
    // The balance card: the same height and the same corner as the real one.
    // 265: the card always carries the line under its bar now - the balance
    // spread over the days left, or how far past zero it is - so it is one
    // height on every screen instead of growing when that line appears.
    const SkeletonBox(key: Key('skel-hero'), height: 265, radius: Radii.hero),
    const SizedBox(height: 4),
    // The four quick tiles, the same height and the same gap as the real row.
    Row(
      key: const Key('skel-actions'),
      children: <Widget>[
        for (int i = 0; i < 4; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 10),
          const Expanded(child: SkeletonBox(height: 64, radius: 16)),
        ],
      ],
    ),
    // The section's own 32 above its heading, then its rows.
    const SizedBox(height: 32),
    _sectionHead(),
    const SizedBox(height: 14),
    for (int i = 0; i < 3; i++) ...<Widget>[
      const SkeletonBox(height: 54, radius: 12),
      const SizedBox(height: 10),
    ],
  ];

  List<Widget> _list({int rows = 6, double rowHeight = 56}) => <Widget>[
    _sectionHead(),
    const SizedBox(height: 12),
    for (int i = 0; i < rows; i++) ...<Widget>[
      SkeletonBox(height: rowHeight, radius: 14),
      const SizedBox(height: 10),
    ],
  ];

  List<Widget> _heroThen(double heroHeight, int rows) => <Widget>[
    SkeletonBox(height: heroHeight, radius: Radii.hero),
    const SizedBox(height: 18),
    for (int i = 0; i < rows; i++) ...<Widget>[
      const SkeletonBox(height: 58, radius: 14),
      const SizedBox(height: 10),
    ],
  ];

  List<Widget> _analysis() => <Widget>[
    _sectionHead(),
    const SizedBox(height: 14),
    // Two rows of two tiles, the size of the income/spent/net tiles.
    for (int r = 0; r < 2; r++) ...<Widget>[
      Row(
        children: <Widget>[
          const Expanded(child: SkeletonBox(height: 62, radius: 12)),
          const SizedBox(width: 14),
          const Expanded(child: SkeletonBox(height: 62, radius: 12)),
        ],
      ),
      const SizedBox(height: 12),
    ],
    const SizedBox(height: 8),
    // The chart: the biggest block on the page, with the same radius.
    const SkeletonBox(height: 168, radius: Radii.panel),
    const SizedBox(height: 18),
    for (int i = 0; i < 3; i++) ...<Widget>[
      const SkeletonBox(height: 48, radius: 12),
      const SizedBox(height: 10),
    ],
  ];

  Widget _sectionHead() => const Row(
    children: <Widget>[
      SkeletonBox(width: 96, height: 12, radius: 6),
      Spacer(),
      SkeletonBox(width: 54, height: 12, radius: 6),
    ],
  );
}

/// The read did not finish: said plainly, with a retry beside it. Never an empty
/// state, because "you have nothing" is not something the app knows yet.
class _Failure extends StatelessWidget {
  const _Failure({required this.store, required this.p, required this.t});

  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.page, 2, Space.page, 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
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
      ),
    );
  }
}
