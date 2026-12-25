import 'package:flutter/material.dart';

/// Motion for the whole app, in one place: short, fast, and never in the way.
/// Nothing here gates a tap or a save; every animation is decoration over a
/// state that has already changed.
const Duration kPageIn = Duration(milliseconds: 320);
const Duration kPageOut = Duration(milliseconds: 220);
const Duration kSheetIn = Duration(milliseconds: 300);
const Duration kSheetOut = Duration(milliseconds: 200);

/// A popup: the answer to a tap, so it is in place before the eye settles.
const Duration kDialogIn = Duration(milliseconds: 180);
const Duration kDialogOut = Duration(milliseconds: 130);
const Duration kCount = Duration(milliseconds: 520);
const Duration kGrow = Duration(milliseconds: 460);

/// A figure arriving, and a figure changing: short, and never a count.
const Duration kValueIn = Duration(milliseconds: 190);
const Duration kValueOut = Duration(milliseconds: 130);

/// The bottom sheet timing, handed to showModalBottomSheet so every sheet in
/// the app rises with the same weight and leaves faster than it arrived.
const AnimationStyle kSheetStyle = AnimationStyle(
  duration: kSheetIn,
  reverseDuration: kSheetOut,
  curve: Curves.easeOutCubic,
  reverseCurve: Curves.easeInCubic,
);

/// A pushed page slides in a short distance and fades, so the eye follows the
/// new screen instead of cutting to it. The distance is small on purpose: a
/// long slide reads as slow even when the timing is short.
Route<T> appPageRoute<T>(Widget child) {
  return PageRouteBuilder<T>(
    // Opaque, and that is the fix for two screens drawn over each other: a
    // non-opaque route keeps the route below it painted for good, so a page
    // whose own background is transparent (the sign-in gate is) composites the
    // screen underneath into itself. The fade still plays over the page below
    // while the transition runs; once it ends, the page below is gone.
    opaque: true,
    transitionDuration: kPageIn,
    reverseTransitionDuration: kPageOut,
    pageBuilder: (
      BuildContext context,
      Animation<double> a,
      Animation<double> b,
    ) => child,
    transitionsBuilder:
        (
          BuildContext context,
          Animation<double> a,
          Animation<double> b,
          Widget kid,
        ) {
          final Animation<double> eased = CurvedAnimation(
            parent: a,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: eased,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.06),
                end: Offset.zero,
              ).animate(eased),
              child: kid,
            ),
          );
        },
  );
}

/// A money figure that arrives rather than counts.
///
/// It used to tick from its old value to the new one, and the tester read the
/// ticking as a wrong number before the right one appeared ("108.74" on the way
/// to 130). A figure now fades and rises into place, and a change crosses over
/// from the old value to the new: no intermediate number is ever drawn, so the
/// screen never shows a figure that is not true.
class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount({
    super.key,
    required this.value,
    required this.builder,
    this.style,
    this.fromZeroOnFirst = false,
  });

  final double value;
  final Widget Function(BuildContext context, double value) builder;
  final TextStyle? style;

  /// Kept so existing call sites keep compiling. It is ignored: a figure is
  /// true the moment it is drawn, which is the point of the change.
  final bool fromZeroOnFirst;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: kValueIn,
      reverseDuration: kValueOut,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget child, Animation<double> a) {
        final Animation<double> eased = CurvedAnimation(
          parent: a,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: eased,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(eased),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(
        key: ValueKey<String>(value.toStringAsFixed(2)),
        child: builder(context, value),
      ),
    );
  }
}

/// A figure written as text - a formatted amount with its currency - that
/// arrives and changes with the same motion as [AnimatedAmount]. For the places
/// that hold a string rather than a number.
class FadeValue extends StatelessWidget {
  const FadeValue({super.key, required this.value, required this.style});

  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: kValueIn,
      reverseDuration: kValueOut,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget child, Animation<double> a) {
        final Animation<double> eased = CurvedAnimation(
          parent: a,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: eased,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(eased),
            child: child,
          ),
        );
      },
      child: Text(
        value,
        key: ValueKey<String>(value),
        style: style,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

/// Grows a widget from nothing to full size once, when it first appears. Used
/// for bars and charts so a screen fills in rather than snapping to its final
/// state. [delay] staggers rows without changing how long any one takes.
class GrowIn extends StatefulWidget {
  const GrowIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.axis = Axis.horizontal,
  });

  final Widget child;
  final Duration delay;

  /// Bars grow along their length; charts scale about their centre.
  final Axis axis;

  @override
  State<GrowIn> createState() => _GrowInState();
}

class _GrowInState extends State<GrowIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: kGrow,
  );

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext context, Widget? kid) {
        final double t = Curves.easeOutCubic.transform(_c.value);
        if (widget.axis == Axis.horizontal) {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: t,
              heightFactor: 1,
              // Start-aligned, not centred: a bar grows from its origin. The
              // default here is centre, which put the fill in the middle of
              // its own track.
              alignment: AlignmentDirectional.centerStart,
              child: kid,
            ),
          );
        }
        return Transform.scale(
          scale: 0.96 + 0.04 * t,
          child: Opacity(opacity: t, child: kid),
        );
      },
      child: widget.child,
    );
  }
}

/// A slow pulse, for the one dot on the Automation page that means "this is
/// running right now". Two seconds a breath: alive, not blinking.
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, required this.color, this.size = 9});
  final Color color;
  final double size;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext context, Widget? _) {
        final double t = _c.value;
        // A ring that expands and fades, over a steady core.
        return SizedBox(
          width: widget.size * 2.4,
          height: widget.size * 2.4,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: widget.size * (1 + 1.1 * t),
                height: widget.size * (1 + 1.1 * t),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: 0.30 * (1 - t)),
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A row arriving: a short fade with a small rise, staggered by its position so
/// a list fills in rather than switching on. The stagger is capped at eight
/// rows and 26ms apart, so a long list is fully in within a fifth of a second
/// and never still filling while he scrolls.
/// Wraps a list so each child arrives just after the one above it. The long
/// static screens (Settings, Automation) use it so nothing on them appears all
/// at once.
List<Widget> staggerList(List<Widget> children) => <Widget>[
  for (int i = 0; i < children.length; i++)
    StaggerIn(index: i, child: children[i]),
];

class StaggerIn extends StatefulWidget {
  const StaggerIn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final int _index = widget.index.clamp(0, 8);
  late final Duration _delay = Duration(milliseconds: 26 * _index);
  late final Duration _total = _delay + const Duration(milliseconds: 220);
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _total,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    // The delay is part of the same timeline rather than a timer of its own: a
    // timer left running is a frame the test never settles and, in the app, a
    // callback that can land after the row is gone.
    curve: Interval(
      _total.inMilliseconds == 0
          ? 0
          : _delay.inMilliseconds / _total.inMilliseconds,
      1,
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (BuildContext context, Widget? kid) {
        final double t = _t.value;
        // Fade only, in place. A block that rose as it appeared read as the
        // page sliding up under the skeleton - the tester saw the card climb
        // out from under the grey blocks. Content now arrives where it will
        // stay; only its opacity changes.
        return Opacity(
          opacity: t,
          // A block that is still fading in is still there: a screen reader
          // must be able to read the whole screen the moment it opens, not
          // wait out the animation.
          alwaysIncludeSemantics: true,
          child: kid,
        );
      },
      child: widget.child,
    );
  }
}

/// A row or a button that answers the finger: it dips a little while it is
/// held and comes back on release, so a tap is felt before anything changes on
/// screen. It never delays the tap itself - the callback fires exactly as a
/// plain GestureDetector's would.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.985,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// A plain fade for a line of text that appears rather than arrives: an empty
/// state, a hint. No height factor, so it is safe anywhere in a scroll view.
class FadeIn extends StatefulWidget {
  const FadeIn({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: CurvedAnimation(parent: _c, curve: Curves.easeOut),
    child: widget.child,
  );
}
