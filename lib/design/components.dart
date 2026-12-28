import 'dart:math' as math;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/attachments.dart';
import '../data/store.dart';
import '../review.dart';
import '../screens/assistant_page.dart';
import '../screens/settings_page.dart';
import '../data/format.dart';
import 'motion.dart';
import 'privacy.dart';
import 'theme.dart';
import 'trial_bar.dart';
import 'tokens.dart';

/// The M mark: accent tile, white M.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    // The app's own icon, the one on the launcher, rather than a redrawn M in
    // the accent colour. At header size the navy tile still reads on black
    // because the mark itself is white; on the light canvas the tile is what
    // carries it.
    return Container(
      width: size,
      height: size,
      // The glow lives inside the tile's own bounds as a ring rather than as an
      // outer shadow: an outer shadow is clipped on some screens and not on
      // others, which made one element look like two.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(color: p.accentBloom, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset(
          'assets/brand/app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// .mt-topbar: brand on the leading edge, round 42px actions on the trailing.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    this.leading,
    this.showPrivacy = true,
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Whether the eye sits in this header. Home carries it on its balance card
  /// instead, because that is where the figures are.
  final bool showPrivacy;

  /// The mark on the left. Defaults to the app's own; an account screen passes
  /// the bank's, so the header matches the row he tapped.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    // Rows on the phone that the account has not answered for yet. A thin line
    // under the header says so for as long as it lasts and takes no room from
    // anything: it is 2 points of reserved height whether it shows or not, so
    // the page never moves when it comes and goes.
    final bool goingUp = MoneyScope.of(context).store.pendingWrites > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        MediaQuery.of(context).padding.top + 14,
        Space.page,
        // The line below takes 2 of these 8, so the header is exactly as tall
        // as it was and nothing under it moves.
        6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              // No app icon in the header: he asked for the page title only,
              // with the eye and the avatar on the trailing edge. The slot is
              // still here for a screen that carries something of its own - the
              // account page passes the bank's mark - but nothing is drawn by
              // default, and the title starts where the page starts.
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: 10),
              ],
              // The title block takes the room that is left rather than the room it
              // wants. A long subtitle used to widen the row past the screen and
              // push the three actions off the right edge, which is what made Bills
              // and Budget look different from the pages with short subtitles.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // The name shrinks to fit rather than clipping: a title
                    // that cannot be read is not a title, and the actions beside
                    // it are a fixed size on purpose.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      style: MoneyText.base(
                        p,
                        size: 16,
                        w: FontWeight.w600,
                        tracking: -0.02,
                        height: 1.15,
                        ),
                    ),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          color: p.ink3,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // One actions row on every screen, in the same order: automation,
              // settings, profile. Screens used to pass their own set, so Home had
              // the automation button and every other header did not.
              const SizedBox(width: 8),
              // The eye sits next to the avatar on every screen, in both apps:
              // it is the last thing before him, and the only control that
              // changes what the whole page shows.
              if (showPrivacy) ...<Widget>[
                const PrivacyButton(),
                const SizedBox(width: 8),
              ],
              // The assistant sits beside the avatar on every screen: he asked
              // for it in the header, and it is the same round shape so the
              // two read as one pair of actions rather than a new toolbar.
              const AssistantButton(),
              const SizedBox(width: 8),
              const ProfileButton(),
            ],
          ),
          // The line itself: reserved height either way, so nothing moves.
          SizedBox(
            height: 2,
            child: goingUp
                ? LinearProgressIndicator(
                    minHeight: 2,
                    backgroundColor: Colors.transparent,
                    color: p.accentText.withValues(alpha: 0.55),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// The eye: takes every figure off the screen and puts it back. Same shape and
/// size as the other round header actions, so it reads as one of them.
class PrivacyButton extends StatelessWidget {
  const PrivacyButton({super.key, this.onGradient = false});

  /// On the hero's gradient the button is a quiet glass circle rather than a
  /// surface-coloured one: it has to be findable without competing with the
  /// balance it sits beside.
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    return ValueListenableBuilder<bool>(
      valueListenable: FiguresPrivacy.hidden,
      builder: (BuildContext context, bool hidden, Widget? _) {
        final String label = hidden ? t.showFigures : t.hideFigures;
        // One label, not two. The Semantics above the Tooltip carried the
        // label and the Tooltip carried it again, so a screen reader read
        // "Hide figures. Hide figures" on every page. The child's own
        // semantics are excluded and the tap is declared here instead, so the
        // control is still announced as a toggle and still activates.
        return Semantics(
          button: true,
          toggled: hidden,
          label: label,
          onTap: FiguresPrivacy.toggle,
          excludeSemantics: true,
          child: Tooltip(
            message: label,
            child: GestureDetector(
              onTap: FiguresPrivacy.toggle,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: onGradient ? 34 : 42,
                height: onGradient ? 34 : 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: onGradient
                      ? Colors.white.withValues(alpha: hidden ? 0.22 : 0.14)
                      : (hidden ? p.accentWash : p.surface),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: onGradient
                        ? Colors.white.withValues(alpha: hidden ? 0.55 : 0.30)
                        : (hidden
                              ? p.accentText.withValues(alpha: 0.75)
                              : p.ring),
                  ),
                ),
                child: Icon(
                  hidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: onGradient ? 17 : 20,
                  color: onGradient
                      ? Colors.white
                      : (hidden ? p.accentText : p.ink2),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The way into his own file: his picture when he has set one, his initial
/// when he has not. Shaped as an avatar rather than another round action, so
/// it does not read as a second settings button.
/// The assistant, one tap from every screen: the same round button as the
/// avatar, sitting beside it. He asked for it in the header rather than behind
/// Settings, and a question about his own money should be that close.
class AssistantButton extends StatelessWidget {
  const AssistantButton({super.key});

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyStore? store = MoneyStore.active;
    final String label = t.assistantTitle;
    final VoidCallback? onTap =
        store == null ? null : () => showAssistant(context, store);
    // The label belongs to the Semantics, not to the Semantics and the Tooltip
    // both: on the web the two were read out together ("Assistant Assistant").
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              shape: BoxShape.circle,
              border: Border.all(color: p.ring),
            ),
            child: Icon(Icons.auto_awesome_rounded, size: 19, color: p.accentText),
          ),
        ),
      ),
    );
  }
}

class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyStore? store = MoneyStore.active;
    // In a trial there is no account to have a picture or initials, so the
    // slot is an empty dashed ring - and it opens the notice, because that is
    // the only thing this circle could honestly mean.
    if (store != null && store.trial) {
      final Color ink = TrialBar.ink(p);
      return Semantics(
        button: true,
        label: t.trialBadge,
        child: GestureDetector(
          onTap: () => showTrialNotice(context, store: store, p: p, t: t),
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 42,
            height: 42,
            child: DashedCircle(
              color: ink,
              child: Icon(Icons.person_outline_rounded, size: 20, color: ink),
            ),
          ),
        ),
      );
    }
    final Settings? s = store?.data.settings;
    // The picture is a key into the app's attachment store, never bytes in the
    // ledger document. A record written before this build carried base64 in
    // settings.avatar; that is ignored rather than copied forward.
    final String avatar = store?.avatarKey ?? '';
    final String name = (s?.name ?? '').trim().isEmpty
        ? reviewProfileName.trim()
        : (s?.name ?? '').trim();
    // Two initials, exactly as the profile block draws them, so the circle in
    // the header is the same circle the page shows.
    final String initial = name.isEmpty
        ? ''
        : name
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String w) => w.characters.first)
              .join();
    final Widget initials = initial.isEmpty
        // No name yet: a person, not a question mark, which read as a broken
        // initial rather than an empty one.
        ? Icon(Icons.person_rounded, size: 20, color: p.accentText)
        : Text(
            initial,
            style: MoneyText.base(
              p,
              size: 15,
              w: FontWeight.w700,
              color: p.accentText,
              height: 1.1,
              tracking: 0,
            ),
          );
    final Widget face = avatar.isEmpty
        ? initials
        : FutureBuilder<Uint8List?>(
            future: readPicture(avatar),
            builder: (BuildContext c, AsyncSnapshot<Uint8List?> snap) {
              final Uint8List? bytes = snap.data;
              // Nothing under the key: the initials stand in rather than an
              // empty circle.
              if (bytes == null) return initials;
              return ClipOval(
                child: Image.memory(
                  bytes,
                  width: 42,
                  height: 42,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              );
            },
          );
    final VoidCallback? openProfile = store == null
        ? null
        : () => showSettingsPage(context, store: store);
    // Same one-label rule as the assistant and the eye beside it.
    return Semantics(
      button: true,
      label: t.profileTitle,
      onTap: openProfile,
      excludeSemantics: true,
      child: Tooltip(
        message: t.profileTitle,
        child: GestureDetector(
          onTap: openProfile,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: p.accentText.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            child: face,
          ),
        ),
      ),
    );
  }
}

/// A 42px round action button, the topbar's pill.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.icon,
    this.onTap,
    this.label,
    this.semanticLabel,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final String? label;

  /// What a screen reader says. An icon with no words of its own announces as
  /// an empty button, which is a control nobody can find without seeing it.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final Widget button = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: p.surface,
          shape: BoxShape.circle,
          border: Border.all(color: p.ring),
        ),
        alignment: Alignment.center,
        child: label != null
            ? Text(
                label!,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  w: FontWeight.w600,
                  height: 1,
                ),
              )
            : Icon(icon, size: 19, color: p.ink),
      ),
    );
    if (semanticLabel == null) return button;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: ExcludeSemantics(child: button),
    );
  }
}

/// .mt-monthbar: 40px round nav either side of the month name.
class MonthBar extends StatelessWidget {
  const MonthBar({super.key, required this.label, this.onPrev, this.onNext});
  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.page),
      child: Row(
        children: <Widget>[
          _nav(
            context,
            Icons.chevron_left_rounded,
            onPrev,
            p,
            t.prevMonthLabel,
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: MoneyText.base(
                  p,
                  size: 14.5,
                  w: FontWeight.w500,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ),
          _nav(
            context,
            Icons.chevron_right_rounded,
            onNext,
            p,
            t.nextMonthLabel,
          ),
        ],
      ),
    );
  }

  Widget _nav(
    BuildContext context,
    IconData icon,
    VoidCallback? onTap,
    Palette p,
    String label,
  ) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.surface,
            shape: BoxShape.circle,
            border: Border.all(color: p.ring),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 20, color: p.ink2),
        ),
      ),
    );
  }
}

/// The accent hero: label, the big number, two split cells, a foot row.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.label,
    required this.value,
    required this.currency,
    required this.cells,
    this.footLabel = '',
    this.footValue = '',
    this.negative = false,
    this.contextLine,
    this.valueNumber,
    this.progressLabel,
    this.progress,
    this.warningLine,
    this.warningColor,
    this.corner,
  });

  /// A control in the corner opposite the label, on the gradient itself. Home
  /// puts the eye there: the balance card is where the figures are, so that is
  /// where hiding them belongs.
  final Widget? corner;

  final String label;
  final String value;
  final String currency;
  final List<MapEntry<String, String>> cells;
  final String footLabel;
  final String footValue;
  final bool negative;

  /// A second line under the big number, so it never stands alone.
  final String? contextLine;

  /// The same figure [value] shows, as a number. When it is here the card
  /// counts up to it as the page opens, so the screen arrives with its number
  /// rather than already holding it.
  final double? valueNumber;

  /// "Day 23 of 30", with [progress] drawing the bar under it. The old card had
  /// this and he reads it: it says where in the cycle he is without arithmetic.
  final String? progressLabel;
  final double? progress;

  /// A small line in the warning colour under the progress: what he is over for
  /// the cycle, and what that is measured against. The big number stays what he
  /// has; the bad news is here rather than in the hero.
  final String? warningLine;

  /// The colour of [warningLine]. A balance that still has money is not a
  /// warning: the same line carries the day's figure in the card's own white,
  /// and turns red only when the money is gone.
  final Color? warningColor;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        Space.page,
        0,
        Space.page,
        Space.cardGap,
      ),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.hero),
        gradient: LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: <Color>[heroDeepOf(kAccent), heroMidOf(kAccent), kAccent],
          stops: const <double>[0, 0.55, 1],
        ),
        border: p.bright
            ? null
            : Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: p.heroShadow,
            blurRadius: 40,
            spreadRadius: -18,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      // The corner control is an overlay, not a row: the card keeps the
      // height it had, so a screen's blocks do not move for a button.
      child: Stack(
        children: <Widget>[
          Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            MoneyScope.of(context).strings.ar ? label : label.toUpperCase(),
            style: MoneyText.heroLabel(p, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (Widget kid, Animation<double> a) =>
                        FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.12),
                              end: Offset.zero,
                            ).animate(a),
                            child: kid,
                          ),
                        ),
                    child: valueNumber == null
                        ? Text(
                            value,
                            key: ValueKey<String>(value),
                            style: MoneyText.hero(p),
                          )
                        : AnimatedAmount(
                            value: valueNumber!,
                            fromZeroOnFirst: true,
                            builder: (BuildContext ctx, double v) => Text(
                              formatMoney(v),
                              key: ValueKey<String>(formatMoney(v)),
                              style: MoneyText.hero(p),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                currency,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.72),
                  height: 1.1,
                ),
              ),
            ],
          ),
          if (contextLine != null) ...<Widget>[
            const SizedBox(height: 7),
            Text(
              contextLine!,
              style: MoneyText.base(
                p,
                size: 11.5,
                w: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.74),
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
          const SizedBox(height: 15),
          Row(
            children: <Widget>[
              for (int i = 0; i < cells.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 9),
                Expanded(
                  child: _cell(context, p, cells[i].key, cells[i].value),
                ),
              ],
            ],
          ),
          if (progressLabel != null && progress != null) ...<Widget>[
            const SizedBox(height: 11),
            Text(
              progressLabel!,
              style: MoneyText.base(
                p,
                size: 11,
                w: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.74),
                height: 1.2,
                tracking: 0,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              // The track is dark enough to read as a track, and the fill is
              // solid white: at a glance the two must not look like one bar.
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: progress!.clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (warningLine != null) ...<Widget>[
            const SizedBox(height: 9),
            Text(
              warningLine!,
              style: MoneyText.base(
                p,
                size: 11.5,
                w: FontWeight.w600,
                color: warningColor ?? const Color(0xFFFFD9D9),
                height: 1.2,
                tracking: 0,
              ),
            ),
          ],
          // The foot row only exists when it carries something the card does
          // not already say. With the balance in the hero, repeating it here
          // would print the same number twice on one card.
          if (footLabel.isNotEmpty) ...<Widget>[
            const SizedBox(height: 13),
            Row(
              children: <Widget>[
                Text(
                  footLabel.toUpperCase(),
                  style: MoneyText.label(
                    p,
                    color: Colors.white.withValues(alpha: 0.70),
                  ),
                ),
                const Spacer(),
                Text(
                  '$footValue $currency',
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    w: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.92),
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ],
          ],
        ),
        if (corner != null)
          PositionedDirectional(top: 0, end: 0, child: corner!),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, Palette p, String k, String v) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            k.toUpperCase(),
            style: MoneyText.label(
              p,
              color: Colors.white.withValues(alpha: 0.74),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                child: Text(
                  v,
                  key: ValueKey<String>(v),
                  style: MoneyText.base(
                    p,
                    size: 15.5,
                    w: FontWeight.w600,
                    color: Colors.white,
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The four quick tiles: Expense, Income, Transfer, Budget.
class QuickRow extends StatelessWidget {
  const QuickRow({super.key, required this.labels, required this.icons});
  final List<String> labels;
  final List<IconData> icons;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.page,
        0,
        Space.page,
        Space.cardGap,
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < labels.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
                decoration: cardDecoration(p, radius: Radii.tile),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icons[i], size: 21, color: Colors.white),
                    ),
                    const SizedBox(height: 9),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labels[i],
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w500,
                          color: p.ink2,
                          height: 1.1,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A dark tile in both modes: the goal card.
class GoalTile extends StatelessWidget {
  const GoalTile({
    super.key,
    required this.kicker,
    required this.name,
    required this.saved,
    required this.target,
    required this.currency,
    required this.ofLabel,
  });
  final String kicker;
  final String name;
  final double saved;
  final double target;
  final String currency;
  final String ofLabel;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final double pct = target <= 0 ? 0 : (saved / target).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.fromLTRB(
        Space.page,
        0,
        Space.page,
        Space.cardGap,
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF101A33),
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0x66000000),
            blurRadius: 30,
            spreadRadius: -18,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            kicker.toUpperCase(),
            style: MoneyText.label(p, color: const Color(0x8FFFFFFF)),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: MoneyText.base(
              p,
              size: 15,
              w: FontWeight.w600,
              color: Colors.white,
              height: 1.2,
              tracking: -0.02,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  formatMoney(saved),
                  style: MoneyText.base(
                    p,
                    size: 18,
                    w: FontWeight.w700,
                    color: Colors.white,
                    height: 1.1,
                    tracking: -0.02,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '$ofLabel ${formatMoney(target)} $currency',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: const Color(0xA6FFFFFF),
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '· ${localizeDigits('${(pct * 100).round()}%')}',
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: const Color(0xA6FFFFFF),
                    height: 1.1,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Bar(
            value: pct,
            height: 6,
            track: const Color(0x33FFFFFF),
            fill: Colors.white,
          ),
        ],
      ),
    );
  }
}

/// A one-line picker: it shows the current choice and opens a list. Used where
/// the options can grow (accounts, categories), so the row keeps its width and
/// a long name is cut rather than pushing everything else aside.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.value,
    required this.onTap,
    required this.palette,
    this.icon,
    this.muted = false,
  });

  final String value;
  final VoidCallback onTap;

  /// Passed in rather than read from the scope: this field is used inside
  /// bottom sheets, which are built above the scope and would throw.
  final Palette palette;
  final IconData? icon;

  /// Drawn quieter when it is showing "all" rather than a specific choice.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final Palette p = palette;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.ring),
        ),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 16, color: muted ? p.ink3 : p.ink2),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: muted ? FontWeight.w500 : FontWeight.w600,
                  color: muted ? p.ink3 : p.ink,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.expand_more_rounded, size: 18, color: p.ink3),
          ],
        ),
      ),
    );
  }
}

/// The list behind a [PickerField]. Returns the chosen index, or null when he
/// backs out without choosing.
Future<int?> showPickerList(
  BuildContext context, {
  required String title,
  required List<String> options,
  required int selected,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required MoneyStore store,
}) {
  return showModalBottomSheet<int>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    sheetAnimationStyle: kSheetStyle,
    builder: (BuildContext ctx) => MoneyScope(
      palette: p,
      strings: t,
      rtl: ar,
      store: store,
      child: Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            14,
            Space.page,
            14 + bottomInset(context),
          ),
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Radii.panel),
            ),
            border: Border.all(color: p.ring),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: MoneyText.base(
                  p,
                  size: 15,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    for (int i = 0; i < options.length; i++)
                      GestureDetector(
                        onTap: () => Navigator.of(ctx).pop(i),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  options[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MoneyText.base(
                                    p,
                                    size: 13.5,
                                    w: i == selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: i == selected ? p.accentText : p.ink,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                              if (i == selected)
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: p.accentText,
                                ),
                            ],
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

/// A 6px progress bar.
class Bar extends StatelessWidget {
  const Bar({
    super.key,
    required this.value,
    this.height = 6,
    this.track,
    this.fill,
  });
  final double value;
  final double height;
  final Color? track;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.control),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: ColoredBox(color: track ?? p.track)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GrowIn(
                axis: Axis.horizontal,
                child: FractionallySizedBox(
                  widthFactor: value.clamp(0.0, 1.0),
                  heightFactor: 1,
                  // GrowIn hands its child a tight width so the bar can grow,
                  // which leaves this box filling the whole track; without this
                  // the fill itself sat centred inside it. Directional, so it
                  // starts from the right in Arabic.
                  alignment: AlignmentDirectional.centerStart,
                  child: ColoredBox(color: fill ?? kAccent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain surface card with the app's ring and padding.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        Space.page,
        0,
        Space.page,
        Space.cardGap,
      ),
      padding: padding,
      decoration: cardDecoration(p, radius: Radii.panel),
      child: child,
    );
  }
}

/// Card head: title on the leading edge, a link on the trailing edge.
class SectionHead extends StatelessWidget {
  const SectionHead({super.key, required this.title, this.link, this.onTap});
  final String title;
  final String? link;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: MoneyText.h(p),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (link != null)
          GestureDetector(
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(link!, style: MoneyText.link(p)),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 15,
                  color: p.accentText,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One transaction row: plain glyph, title, sub, amount.
class MoneyRow extends StatelessWidget {
  const MoneyRow({
    super.key,
    required this.title,
    required this.sub,
    required this.amount,
    required this.isIncome,
    this.icon,
    this.iconColor,
    this.showTop = true,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.note = '',
    this.neutral = false,
    this.uploading = false,
  });
  final String title;
  final String sub;
  final String amount;
  final bool isIncome;

  /// Money moving between two of his own accounts: not income, not spending,
  /// so it carries no sign at all and neither the in nor the out colour.
  final bool neutral;
  final IconData? icon;

  /// A category's own colour, when the icon is a category's mark.
  final Color? iconColor;
  final bool showTop;
  final VoidCallback? onTap;

  /// A press and hold. On Activity it opens the row's own menu; nothing else
  /// uses it yet.
  final VoidCallback? onLongPress;

  /// Ticked in a multi-selection: the row carries the accent and a check.
  final bool selected;

  /// A second, smaller line under the amount. A charge on a credit card puts
  /// its due date here, in the same place and words the Accounts row uses.
  final String note;

  /// The row is on the phone and not yet on the account. Drawn as a small mark
  /// beside the amount - the row is already usable, and nothing covers the
  /// screen while the write goes up.
  final bool uploading;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final Widget row = Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: BoxDecoration(
        color: selected ? kAccent.withValues(alpha: 0.14) : null,
        border: showTop && !selected
            ? Border(top: BorderSide(color: p.ring))
            : null,
        borderRadius: selected ? BorderRadius.circular(12) : null,
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          // A bare mark on every row. The tile behind income rows made one row
          // on a list of six look like a different kind of row.
          SizedBox(
            width: 30,
            height: 30,
            child: Center(
              child: Icon(
                icon ??
                    (neutral
                        ? Icons.swap_horiz_rounded
                        : (isIncome
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded)),
                size: 16,
                color: iconColor ?? (isIncome && !neutral ? p.pos : p.ink3),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w600,
                    height: 1.25,
                    tracking: -0.01,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (uploading) ...<Widget>[
            SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(strokeWidth: 1.4, color: p.ink3),
            ),
            const SizedBox(width: 6),
          ],
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  neutral ? amount : '${isIncome ? '+' : '-'}$amount',
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w600,
                    color: isIncome && !neutral ? p.pos : p.ink,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
                if (note.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    note,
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
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null && onLongPress == null) return row;
    // Every list row answers the finger the same way, whichever screen it is on.
    return Pressable(onTap: onTap, onLongPress: onLongPress, child: row);
  }
}

/// Donut plus legend: "Where it went".
/// One hue set for category charts, shared by every Home variant: a fixed
/// colour per category, the same in every accent and both modes. A category's
/// colour is how he recognises it at a glance, so it cannot move when he
/// changes the theme. The accent is deliberately not in this set: the chart is
/// data, the accent is chrome.
const List<Color> kCategoryHues = <Color>[
  Color(0xFFE0A05F), // amber
  Color(0xFF9DBE4E), // lime
  Color(0xFF4FA85C), // green
  Color(0xFF3FA9C9), // cyan
  Color(0xFFA05CD0), // orchid
  Color(0xFFD2537A), // coral
];

class DonutCard extends StatelessWidget {
  const DonutCard({
    super.key,
    required this.title,
    required this.link,
    required this.center,
    required this.caption,
    required this.rows,
  });
  final String title;
  final String link;
  final String center;
  final String caption;
  final List<MapEntry<String, double>> rows;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final double total = rows.fold<double>(
      0,
      (double a, MapEntry<String, double> e) => a + e.value,
    );
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionHead(title: title, link: link),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              SizedBox(
                width: 108,
                height: 108,
                child: CustomPaint(
                  painter: _DonutPainter(
                    values: rows
                        .map((MapEntry<String, double> e) => e.value)
                        .toList(),
                    colors: <Color>[
                      for (int i = 0; i < rows.length; i++)
                        kCategoryHues[i % kCategoryHues.length],
                    ],
                    track: p.track,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              center,
                              style: MoneyText.base(
                                p,
                                size: 15.5,
                                w: FontWeight.w700,
                                height: 1.1,
                                tracking: -0.02,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          caption,
                          style: MoneyText.base(
                            p,
                            size: 10,
                            color: p.ink3,
                            height: 1.1,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < rows.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: kCategoryHues[i % kCategoryHues.length],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                rows[i].key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MoneyText.base(
                                  p,
                                  size: 12.5,
                                  color: p.ink2,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              formatMoney(rows[i].value),
                              style: MoneyText.base(
                                p,
                                size: 12.5,
                                w: FontWeight.w600,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (total == 0)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          caption,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            color: p.ink3,
                            height: 1.3,
                            tracking: 0,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.values,
    required this.colors,
    required this.track,
  });
  final List<double> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const double stroke = 13;
    final Rect rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final Paint base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);

    final double total = values.fold<double>(0, (double a, double b) => a + b);
    if (total <= 0) return;
    double start = -math.pi / 2;
    const double gap = 0.055;
    for (int i = 0; i < values.length; i++) {
      final double sweep = (values[i] / total) * (math.pi * 2);
      if (sweep <= gap) continue;
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = colors[i % colors.length];
      canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.values != values || old.colors != colors;
}

/// Rounded segmented filter, the app's .mt-seg.
class SegmentedFilter extends StatelessWidget {
  const SegmentedFilter({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
  });
  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: options.length,
        separatorBuilder: (BuildContext c, int i) => const SizedBox(width: 8),
        itemBuilder: (BuildContext c, int i) {
          final bool on = i == index;
          return GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? kAccent : p.surface,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: on ? Colors.transparent : p.ring),
              ),
              child: Text(
                options[i],
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w500,
                  color: on ? Colors.white : p.ink2,
                  height: 1,
                  tracking: 0,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The search field, .mt-search.
class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.hint, this.onChanged});
  final String hint;
  final ValueChanged<String>? onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final TextEditingController _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final bool ar = scope.strings.ar;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search_rounded, size: 18, color: p.ink3),
          const SizedBox(width: 9),
          Expanded(
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: <Widget>[
                if (_c.text.isEmpty)
                  IgnorePointer(
                    child: Text(
                      widget.hint,
                      style: MoneyText.base(
                        p,
                        size: 13.5,
                        color: p.ink3,
                        height: 1.4,
                        tracking: 0,
                      ),
                    ),
                  ),
                TextField(
                  controller: _c,
                  onChanged: (String v) {
                    setState(() {});
                    widget.onChanged?.call(v);
                  },
                  textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: TextAlign.start,
                  cursorColor: kAccent,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    height: 1.4,
                    tracking: 0,
                  ),
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A horizontally scrolling chip, .mt-chip.
class ChipRow extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: labels.length,
        separatorBuilder: (BuildContext c, int i) => const SizedBox(width: 8),
        itemBuilder: (BuildContext c, int i) {
          final bool on = i == index;
          return GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? p.accentWash : p.surface,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: on ? p.accentLine : p.ring),
              ),
              child: Text(
                labels[i],
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w500,
                  color: on ? p.accentText : p.ink2,
                  height: 1,
                  tracking: 0,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The floating dock, .mt-tabs: 68 high, radius 22, accent bar over the tab.
class Dock extends StatefulWidget {
  const Dock({
    super.key,
    required this.labels,
    required this.icons,
    required this.index,
    required this.onChanged,
  });

  /// The names are still passed in: they are what a screen reader reads for a
  /// tab that now has no text under it.
  final List<String> labels;
  final List<IconData> icons;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  State<Dock> createState() => _DockState();
}

class _DockState extends State<Dock> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );

  /// The slot the fill is on, as a fraction of the bar: a double, because the
  /// fill travels between slots rather than jumping. It is what makes the bar
  /// answer a tap with movement instead of a swap.
  double _pos = 0;
  double _target = 0;
  Animation<double>? _travel;

  @override
  void initState() {
    super.initState();
    _pos = widget.index.toDouble();
    _target = _pos;
  }

  @override
  void didUpdateWidget(Dock old) {
    super.didUpdateWidget(old);
    if (widget.index != _target) {
      _travel = Tween<double>(
        begin: _pos,
        end: widget.index.toDouble(),
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
      _target = widget.index.toDouble();
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final double safe = bottomInset(context);
    return Positioned(
      // Inset from the sides and off the bottom edge, like the bar he pointed
      // at: a pill that floats over the screen rather than a strip glued to it.
      left: 20,
      right: 20,
      bottom: 16 + safe,
      child: Semantics(
        container: true,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: p.dock,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: p.ring),
            boxShadow: <BoxShadow>[
              // A shadow that sits under the pill, not a plate around it: the
              // page has to stay visible right up to the pill's edge, so this
              // stays tight and light instead of spreading a dark slab that
              // welds the bar to the strip below it.
              BoxShadow(
                color: const Color(0x26030822),
                blurRadius: 18,
                spreadRadius: -6,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final int n = widget.labels.length;
              final double slot = box.maxWidth / n;
              const double pillWidth = 46;
              return AnimatedBuilder(
                animation: _c,
                builder: (BuildContext context, Widget? _) {
                  if (_travel != null) _pos = _travel!.value;
                  return Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      // The fill itself, travelling under the icons.
                      PositionedDirectional(
                        start: _pos * slot + (slot - pillWidth) / 2,
                        child: IgnorePointer(
                          child: Container(
                            width: pillWidth,
                            height: 36,
                            decoration: BoxDecoration(
                              color: kAccent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          for (int i = 0; i < n; i++)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: i == widget.index,
                                label: widget.labels[i],
                                excludeSemantics: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => widget.onChanged(i),
                                  child: Center(
                                    child: SizedBox(
                                      width: pillWidth,
                                      height: 36,
                                      child: TweenAnimationBuilder<double>(
                                        tween: Tween<double>(
                                          end: i == widget.index ? 1 : 0,
                                        ),
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        builder:
                                            (
                                              BuildContext context,
                                              double t,
                                              Widget? _,
                                            ) => Transform.scale(
                                              // The chosen icon lifts a little as
                                              // its fill arrives, and the colour
                                              // crosses over with it rather than
                                              // switching in one frame.
                                              scale: 1 + 0.14 * t,
                                              child: Icon(
                                                widget.icons[i],
                                                size: 24,
                                                color: Color.lerp(
                                                  p.ink3,
                                                  Colors.white,
                                                  t,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Placeholder body for the screens still to come.
class PlaceholderBody extends StatelessWidget {
  const PlaceholderBody({super.key, required this.title, required this.note});
  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.page),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: cardDecoration(p, radius: Radii.panel),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(title, style: MoneyText.h(p), textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                note,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A section of the canvas: a hairline, a small caps label, an optional
/// trailing figure and link, then the content. This is the card replacement in
/// the approved Home B language, shared by every screen.
class CanvasSection extends StatelessWidget {
  const CanvasSection({
    super.key,
    required this.label,
    required this.child,
    this.trailing,
    this.onTrailing,
    this.value,
    this.valueColor,
    this.top = 32,
    this.reserveEnd = 0,
  });

  final String label;
  final Widget child;
  final String? trailing;
  final VoidCallback? onTrailing;

  /// A figure that belongs to the section as a whole, such as its total.
  final String? value;

  /// Set when that figure is a change rather than a level, so it carries the
  /// same colour rule as every other change figure.
  final Color? valueColor;
  final double top;

  /// Room kept free on the trailing edge for the add button, which floats over
  /// the bottom of every screen on that side - the left in Arabic, the right in
  /// English. A section that sits low enough to land under it passes the
  /// button's width here, so its link is never under the button.
  final double reserveEnd;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.page, top, Space.page, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(height: 1, color: p.ring),
          if (label.isNotEmpty ||
              value != null ||
              trailing != null) ...<Widget>[
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(label.toUpperCase(), style: MoneyText.label(p)),
                ),
                if (value != null)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      value!,
                      style: MoneyText.base(
                        p,
                        size: 12.5,
                        w: FontWeight.w600,
                        color: valueColor,
                        height: 1.1,
                        tracking: 0,
                      ),
                    ),
                  ),
                if (trailing != null) ...<Widget>[
                  if (value != null) const SizedBox(width: 12),
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: reserveEnd),
                    child: GestureDetector(
                      onTap: onTrailing,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            trailing!,
                            style: onTrailing == null
                                ? MoneyText.base(
                                    p,
                                    size: 12,
                                    w: FontWeight.w600,
                                    color: p.ink3,
                                    height: 1.1,
                                    tracking: 0,
                                  )
                                : MoneyText.link(p),
                          ),
                          if (onTrailing != null) ...<Widget>[
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 15,
                              color: p.accentText,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// One horizontal bar, split by category: readable at a glance.
class CategoryBar extends StatelessWidget {
  const CategoryBar({
    super.key,
    required this.values,
    required this.total,
    this.height = 14,
    this.colors,
  });
  final List<double> values;
  final double total;
  final double height;

  /// The same colours, in the same order, as the rows under the bar.
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    if (total <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: p.track,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < values.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: (values[i] / total * 1000).round().clamp(1, 1000),
                child: ColoredBox(
                  color: (colors != null && i < colors!.length)
                      ? colors![i]
                      : kCategoryHues[i % kCategoryHues.length],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One category line under a CategoryBar: dot, name, share, figure.
class CategoryShareRow extends StatelessWidget {
  const CategoryShareRow({
    super.key,
    required this.name,
    required this.value,
    required this.share,
    required this.color,
    this.showTop = true,
    this.trailing,
    this.icon,
  });

  final String name;
  final double value;
  final double share;
  final Color color;
  final bool showTop;
  final String? trailing;

  /// The category's own mark, drawn in its colour. Rows that are not
  /// categories (an account, say) keep the plain dot.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      constraints: const BoxConstraints(minHeight: Space.rowTall),
      decoration: BoxDecoration(
        border: showTop ? Border(top: BorderSide(color: p.ring)) : null,
      ),
      padding: const EdgeInsets.symmetric(vertical: Space.s3),
      child: Row(
        children: <Widget>[
          if (icon != null)
            SizedBox(width: 22, child: Icon(icon, size: 18, color: color))
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MoneyText.base(
                p,
                size: 13,
                w: FontWeight.w500,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
          if (trailing != null) ...<Widget>[
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                trailing!,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              localizeDigits('${(share * 100).round()}%'),
              style: MoneyText.base(
                p,
                size: 11.5,
                color: p.ink3,
                height: 1.2,
                tracking: 0,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // A six-figure amount (109,208.60) used to wrap onto a second line in
          // this column, so the row read as two numbers. The column is wider now
          // and the figure shrinks to fit rather than breaking.
          SizedBox(
            width: 74,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  formatMoney(value),
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.end,
                  style: MoneyText.base(
                    p,
                    size: 13,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One point on a grouped bar chart: two series and an optional tick label.
class ChartPoint {
  const ChartPoint({required this.a, required this.b, this.tick = '', this.at});
  final double a;
  final double b;
  final String tick;

  /// Where this point sits across the chart, 0 at the first day of the axis and
  /// 1 at the last. Null means "space the points evenly", which is right for a
  /// month per point; a day inside a period is placed by its own date, so the
  /// line stops at today instead of being stretched to the edge.
  final double? at;
}

/// Grouped bars straight on the canvas, no card. Pass [single] to draw one
/// series only, centred.
class BarsChart extends StatelessWidget {
  const BarsChart({
    super.key,
    required this.points,
    required this.colorA,
    required this.colorB,
    this.height = 148,
    this.single = false,
  });

  final List<ChartPoint> points;
  final Color colorA;
  final Color colorB;
  final double height;
  final bool single;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarsPainter(
          points: points,
          colorA: colorA,
          colorB: colorB,
          baseline: p.ring,
          tickColor: p.ink3,
          single: single,
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.points,
    required this.colorA,
    required this.colorB,
    required this.baseline,
    required this.tickColor,
    required this.single,
  });

  final List<ChartPoint> points;
  final Color colorA;
  final Color colorB;
  final Color baseline;
  final Color tickColor;
  final bool single;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const double tickBand = 16;
    final double chartH = size.height - tickBand;
    double maxV = 0;
    for (final ChartPoint pt in points) {
      // In single mode only the drawn series sets the scale, otherwise a series
      // that is not drawn (a monthly salary, say) flattens every bar.
      if (!single && pt.a > maxV) maxV = pt.a;
      if (pt.b > maxV) maxV = pt.b;
    }
    if (maxV <= 0) maxV = 1;

    canvas.drawLine(
      Offset(0, chartH),
      Offset(size.width, chartH),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );

    final double slot = size.width / points.length;
    final double barW = single
        ? math.min(slot * 0.62, 64)
        : math.min(slot * 0.34, 18);
    final double radius = math.min(barW / 2, 6);

    // Where the last tick drawn ended, so the next one can be dropped instead of
    // landing on top of it. Two month names overprinted read as neither of
    // them, and at 320 points a twelve-month axis has room for every other one.
    double lastTickRight = -1e9;
    for (int i = 0; i < points.length; i++) {
      final ChartPoint pt = points[i];
      final double x = slot * i + slot / 2;
      if (single) {
        _bar(
          canvas,
          x - barW / 2,
          barW,
          (pt.b / maxV) * chartH,
          chartH,
          colorB,
          radius,
        );
      } else {
        _bar(
          canvas,
          x - barW - 0.5,
          barW,
          (pt.a / maxV) * chartH,
          chartH,
          colorA,
          radius,
        );
        _bar(
          canvas,
          x + 0.5,
          barW,
          (pt.b / maxV) * chartH,
          chartH,
          colorB,
          radius,
        );
      }
      if (pt.tick.isNotEmpty) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: pt.tick,
            style: TextStyle(
              fontFamily: kFont,
              fontFamilyFallback: kFontFallback,
              fontSize: 9.5,
              color: tickColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final double left = x - tp.width / 2;
        if (left >= lastTickRight + 6) {
          tp.paint(canvas, Offset(left, chartH + 3));
          lastTickRight = left + tp.width;
        }
      }
    }
  }

  void _bar(
    Canvas canvas,
    double left,
    double width,
    double h,
    double chartH,
    Color color,
    double radius,
  ) {
    if (h <= 0) return;
    final Rect r = Rect.fromLTWH(left, chartH - h, width, h);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        r,
        topLeft: Radius.circular(radius),
        topRight: Radius.circular(radius),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.points != points || old.single != single;
}

/// One series drawn as a line: a dot on every point, the fill under it faint,
/// and the line drawn on from the left when it first appears. Straight segments
/// rather than a smoothed curve, so the shape is the data and not an
/// interpretation of it.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.points,
    required this.color,
    this.height = 148,
    this.scaleLabel = '',
    this.todayAt,
  });

  final List<ChartPoint> points;
  final Color color;
  final double height;

  /// Where today sits on the same 0..1 axis, when the chart is showing the
  /// period he is in. Null on a finished or future period, where "today" is not
  /// inside the chart at all.
  final double? todayAt;

  /// The top of the scale, written at the head of the chart so a spike has a
  /// value attached to it.
  final String scaleLabel;

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: kGrow,
        curve: Curves.easeOutCubic,
        builder: (BuildContext c, double t, Widget? _) => CustomPaint(
          painter: _LinePainter(
            points: points,
            color: color,
            baseline: p.ring,
            tickColor: p.ink3,
            progress: t,
            rtl: scope.rtl,
            scaleLabel: scaleLabel,
            todayAt: todayAt,
          ),
        ),
      ),
    );
  }
}

/// One rounded bar per day, a dashed average across, and the value written on
/// the tallest bar only.
///
/// The bars grow up from the baseline when the screen opens and again whenever
/// the series changes - a new period or the other tab - so a change is
/// something he sees rather than something that is simply there. Short and
/// staggered, no bounce: the app's motion is a thing arriving, not a thing
/// performing.
class DailyBars extends StatelessWidget {
  const DailyBars({
    super.key,
    required this.values,
    required this.average,
    required this.color,
    this.height = 150,
    this.scaleLabel = '',
    this.labels = const <String>[],
  });

  final List<double> values;
  final double average;
  final Color color;
  final double height;

  /// What each bar stands for, written under it. Empty strings are skipped, so
  /// the caller decides the spacing and the axis never crowds.
  final List<String> labels;

  /// The top of the scale, written over the tallest bar.
  final String scaleLabel;

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    // Reduced motion: the final state, no growth. MediaQuery is the phone's
    // own answer; the app does not override it here.
    final bool still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Widget paint = CustomPaint(
      size: Size.infinite,
      painter: _DailyBarsPainter(
        values: values,
        average: average,
        color: color,
        ring: p.ring,
        ink: p.ink3,
        rtl: scope.rtl,
        scaleLabel: scaleLabel,
        labels: labels,
      ),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: still
          ? paint
          : TweenAnimationBuilder<double>(
              // A new series is a new key, so the bars arrive again instead of
              // the old ones sliding to new heights.
              key: ValueKey<String>(values.join(',')),
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (BuildContext c, double t, Widget? _) => CustomPaint(
                size: Size.infinite,
                painter: _DailyBarsPainter(
                  values: values,
                  average: average,
                  color: color,
                  ring: p.ring,
                  ink: p.ink3,
                  rtl: scope.rtl,
                  scaleLabel: scaleLabel,
                  labels: labels,
                  progress: t,
                ),
              ),
            ),
    );
  }
}

class _DailyBarsPainter extends CustomPainter {
  _DailyBarsPainter({
    required this.values,
    required this.average,
    required this.color,
    required this.ring,
    required this.ink,
    required this.rtl,
    required this.scaleLabel,
    this.labels = const <String>[],
    this.progress = 1,
  });

  final List<double> values;
  final double average;
  final Color color;
  final Color ring;
  final Color ink;
  final bool rtl;
  final String scaleLabel;
  final List<String> labels;
  final double progress;

  /// The middle of bar [i]. The bars are mirrored in Arabic - the oldest at the
  /// right - and everything written under or over a bar has to land on the same
  /// x as the bar itself.
  double _center(int i, double slot, double width, bool rtl) =>
      rtl ? width - i * slot - slot / 2 : i * slot + slot / 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 1 || size.height <= 1) return;
    final double axis = labels.isEmpty ? 16 : 30;
    final double h = size.height - axis;
    double maxV = 0;
    for (final double v in values) {
      if (v > maxV) maxV = v;
    }
    if (maxV <= 0) maxV = 1;
    final double slot = size.width / values.length;
    // A bar keeps its own width when there are only a few of them: one bar
    // stretched across the whole card rounded itself into a circle, which is
    // not a bar and not a number he can compare with anything.
    final double barW = math.max(3.0, math.min(slot * 0.52, 34.0));
    canvas.drawLine(
      Offset(0, h),
      Offset(size.width, h),
      Paint()..color = ring,
    );
    for (int i = 0; i < values.length; i++) {
      final double v = values[i];
      if (v <= 0) continue;
      // Staggered: each bar starts a little after the one before it, and all of
      // them are up well inside half a second.
      final double start = (i / values.length) * 0.45;
      final double t = ((progress - start) / 0.55).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final double bh = (v / maxV) * (h - 14) * t;
      final double x0 = i * slot + (slot - barW) / 2;
      final double x = rtl ? size.width - x0 - barW : x0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, h - bh, barW, math.max(bh, 0.5)),
          Radius.circular(barW / 2),
        ),
        Paint()..color = color.withValues(alpha: v == maxV ? 1 : 0.7),
      );
    }
    // The average, dashed across the whole width.
    if (average > 0) {
      final double avgY = h - (average / maxV) * (h - 14);
      final Paint dash = Paint()
        ..color = ink.withValues(alpha: 0.5)
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 7) {
        canvas.drawLine(
          Offset(x, avgY),
          Offset(math.min(x + 4, size.width), avgY),
          dash,
        );
      }
    }
    // The axis: whatever the caller put under each bar, and nothing else. The
    // label sits on its own bar's x - in Arabic the newest bar is at the left,
    // so its date is too; the labels used to be laid left to right while the
    // bars were mirrored, and the date under a bar belonged to another month.
    // A date that would sit on the one before it is dropped rather than drawn
    // over it, so the axis stays readable whether he spent on five days or
    // thirty.
    double prevLeft = double.nan;
    double prevRight = double.nan;
    for (int i = 0; i < labels.length && i < values.length; i++) {
      final String text = labels[i];
      if (text.isEmpty) continue;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: kFont,
            fontFamilyFallback: kFontFallback,
            fontSize: 9.5,
            color: ink,
          ),
        ),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      final double left = (_center(i, slot, size.width, rtl) - tp.width / 2)
          .clamp(0.0, size.width - tp.width);
      final bool clashes = !prevLeft.isNaN &&
          left < prevRight + 4 &&
          left + tp.width > prevLeft - 4;
      if (clashes) continue;
      tp.paint(canvas, Offset(left, h + 6));
      prevLeft = left;
      prevRight = left + tp.width;
    }

    // The value on the tallest bar, and nowhere else. Never clipped: the label
    // is kept inside the width and above the bar it belongs to.
    if (scaleLabel.isNotEmpty && progress >= 0.999) {
      final int peak = values.indexOf(maxV);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: scaleLabel,
          style: TextStyle(
            fontFamily: kFont,
            fontFamilyFallback: kFontFallback,
            fontSize: 9.5,
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double left =
          (_center(peak, slot, size.width, rtl) - tp.width / 2)
              .clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(left, 0));
    }
  }

  @override
  bool shouldRepaint(_DailyBarsPainter old) =>
      old.progress != progress ||
      old.values != values ||
      old.average != average ||
      old.scaleLabel != scaleLabel;
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.points,
    required this.color,
    required this.baseline,
    required this.tickColor,
    required this.progress,
    required this.rtl,
    required this.scaleLabel,
    required this.todayAt,
  });

  final List<ChartPoint> points;
  final Color color;
  final Color baseline;
  final Color tickColor;
  final double progress;

  /// Time runs the way the page reads: in Arabic the first point sits on the
  /// right, so the chart mirrors with the rest of the screen.
  final bool rtl;
  final String scaleLabel;
  final double? todayAt;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const double tickBand = 16;
    const double top = 8;
    const double side = 6;
    final double chartH = size.height - tickBand;
    // A band of air above the highest point: the curve never touches the top of
    // the chart, so a peak reads as a peak and not as a cut-off.
    final double band = (chartH - top) * 0.12;
    double maxV = 0;
    for (final ChartPoint pt in points) {
      if (pt.b > maxV) maxV = pt.b;
    }
    if (maxV <= 0) maxV = 1;

    canvas.drawLine(
      Offset(0, chartH),
      Offset(size.width, chartH),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );

    final int n = points.length;
    final double usable = size.width - side * 2;
    // Time runs across the whole axis, so a point carries its own place when
    // its date is known; points with no date are spread evenly.
    double xOf(int i) {
      final double f = points[i].at ?? (n == 1 ? 0.5 : i / (n - 1));
      return rtl ? size.width - (side + usable * f) : side + usable * f;
    }

    final List<Offset> pts = <Offset>[
      for (int i = 0; i < n; i++)
        Offset(
          xOf(i),
          chartH - (points[i].b / maxV) * (chartH - top - band),
        ),
    ];

    // The whole path, then only the drawn part of it, so the line arrives
    // rather than appearing.
    // A smooth curve through every point, not a run of straight segments with
    // a corner at each day. Monotone: between two points the curve never rises
    // above the higher one or dips below the lower one, so one spend after a
    // month of zeros is a climb, never a spike and never a bounce under the
    // axis.
    final Path full = _smoothPath(pts);
    final Path drawn = _partial(full, progress);

    if (progress > 0) {
      // Faint fill under the line, so three points still read as a series.
      final Path area = Path.from(drawn)
        ..lineTo(drawn.getBounds().right, chartH)
        ..lineTo(drawn.getBounds().left, chartH)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              color.withValues(alpha: 0.45),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, chartH)),
      );
      canvas.drawPath(
        drawn,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // A dot per point, appearing as the line reaches it. Distance is measured
    // along the segments themselves, so the dots land with the line and not
    // ahead of it.
    // One dot, on the last day. A dot on every day turned a month of small
    // spending into a string of beads and hid the shape of the line.
    if (progress >= 0.999) {
      // A dot where there was money, and nowhere else: a month of small
      // spending was a string of beads when every day carried one, and the
      // zeros are already on the line as the baseline itself.
      for (int i = 0; i < pts.length; i++) {
        if (points[i].b <= 0) continue;
        canvas.drawCircle(
          pts[i],
          5.5,
          Paint()..color = color.withValues(alpha: 0.18),
        );
        canvas.drawCircle(pts[i], 2.8, Paint()..color = color);
      }
      final Offset last = pts.last;
      canvas.drawCircle(last, 6, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(last, 3.2, Paint()..color = color);
    }

    // Where he is in the period. A hairline the whole height of the chart and a
    // dot on the baseline: without it a day number on the axis read as a day of
    // the calendar month, and there was nothing to say which day this is.
    final double? today = todayAt;
    if (today != null) {
      final double tx = rtl
          ? size.width - (side + usable * today)
          : side + usable * today;
      canvas.drawLine(
        Offset(tx, top),
        Offset(tx, chartH),
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(
        Offset(tx, chartH),
        2.8,
        Paint()..color = color.withValues(alpha: 0.9),
      );
    }

    // Same rule as the bars: a tick that would land on the one before it is
    // dropped rather than drawn over it.
    double lastTickRight = -1e9;
    for (int i = 0; i < pts.length; i++) {
      final String tick = points[i].tick;
      if (tick.isEmpty) continue;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: tick,
          style: TextStyle(
            fontFamily: kFont,
            fontFamilyFallback: kFontFallback,
            fontSize: 9.5,
            color: tickColor,
          ),
        ),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      final double x = (pts[i].dx - tp.width / 2).clamp(
        0.0,
        size.width - tp.width,
      );
      if (x >= lastTickRight + 6) {
        tp.paint(canvas, Offset(x, chartH + 3));
        lastTickRight = x + tp.width;
      }
    }

    if (scaleLabel.isNotEmpty) {
      // Two labels, the top of the scale and the middle of it, so a height can
      // be read off the chart instead of guessed at. The top one sits at the
      // highest point the curve reaches, the middle one halfway down.
      void label(String text, double y) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: kFont,
              fontFamilyFallback: kFontFallback,
              fontSize: 9.5,
              color: tickColor.withValues(alpha: 0.85),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(rtl ? size.width - tp.width - 2 : 2, y),
        );
      }

      label(scaleLabel, top);
      final double mid = (chartH - top - band) / 2;
      label(_halfLabel(scaleLabel), top + mid);
    }
  }

  /// Half of the scale's top value, written the way the top one is written.
  String _halfLabel(String top) {
    final String digits = top.replaceAll(RegExp(r'[^0-9.]'), '');
    final double? value = double.tryParse(digits);
    if (value == null || value <= 0) return '';
    final int dot = digits.indexOf('.');
    final int decimals = dot < 0 ? 0 : digits.length - dot - 1;
    final String plain = (value / 2).toStringAsFixed(decimals);
    // The thousands separator the top label carries, kept: the two labels must
    // read as one scale.
    final bool grouped = top.contains(',');
    if (!grouped) return plain;
    final int at = plain.indexOf('.');
    final String whole = at < 0 ? plain : plain.substring(0, at);
    final String rest = at < 0 ? '' : plain.substring(at);
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
      out.write(whole[i]);
    }
    return '$out$rest';
  }

  /// A monotone cubic through [pts].
  ///
  /// Tangents come from the neighbouring points, then are clamped so each span
  /// stays between its own two values: the curve is smooth at every join and
  /// still never overshoots, which is what keeps one value from drawing a spike
  /// or a dip below the baseline.
  Path _smoothPath(List<Offset> pts) {
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length < 3) {
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      return path;
    }
    final int n = pts.length;
    final List<double> slope = <double>[
      for (int i = 0; i < n - 1; i++)
        (pts[i + 1].dy - pts[i].dy) / (pts[i + 1].dx - pts[i].dx),
    ];
    final List<double> tangent = <double>[
      slope.first,
      for (int i = 1; i < n - 1; i++) (slope[i - 1] + slope[i]) / 2,
      slope.last,
    ];
    for (int i = 0; i < n - 1; i++) {
      if (slope[i] == 0) {
        tangent[i] = 0;
        tangent[i + 1] = 0;
      } else {
        final double a = tangent[i] / slope[i];
        final double b = tangent[i + 1] / slope[i];
        final double h = math.sqrt(a * a + b * b);
        if (h > 3) {
          tangent[i] = 3 * a / h * slope[i];
          tangent[i + 1] = 3 * b / h * slope[i];
        }
      }
    }
    for (int i = 0; i < n - 1; i++) {
      final double dx = (pts[i + 1].dx - pts[i].dx) / 3;
      path.cubicTo(
        pts[i].dx + dx,
        pts[i].dy + tangent[i] * dx,
        pts[i + 1].dx - dx,
        pts[i + 1].dy - tangent[i + 1] * dx,
        pts[i + 1].dx,
        pts[i + 1].dy,
      );
    }
    return path;
  }

  Path _partial(Path full, double t) {
    if (t >= 1) return full;
    final Path out = Path();
    for (final dynamic m in full.computeMetrics()) {
      out.addPath(m.extractPath(0.0, m.length * t), Offset.zero);
    }
    return out;
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.progress != progress ||
      old.points != points ||
      old.color != color ||
      old.todayAt != todayAt;
}

/// Fourteen days from today, with a dot under the days something falls due.
/// Fixed-width cells in a row that scrolls sideways: the Arabic weekday names
/// are long words, and squeezing fourteen of them into 390 ran them together.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.days,
    required this.dueDays,
    required this.today,
    required this.ar,
  });

  /// `yyyy-MM-dd`, first one is today.
  final List<String> days;
  final Set<String> dueDays;
  final String today;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    // Seven days, filling the card edge to edge. This was a horizontal list
    // with fixed 40-point cells: it took its content's width, stopped short of
    // the card's inner edge and dropped the seventh day.
    final List<String> shown = days.take(7).toList();
    return SizedBox(
      height: 58,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < shown.length; i++)
            Expanded(
              child: KeyedSubtree(
                key: ValueKey<String>('day-cell-$i'),
                child: _cell(p, shown[i]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(Palette p, String day) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _weekday(day),
            maxLines: 1,
            style: MoneyText.base(
              p,
              size: 9.5,
              w: FontWeight.w600,
              color: day == today ? p.accentText : p.ink3,
              height: 1.1,
              tracking: 0.02,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: day == today ? kAccent : Colors.transparent,
            shape: BoxShape.circle,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              localizeDigits('${int.parse(day.split('-').last)}'),
              style: MoneyText.base(
                p,
                size: 11,
                w: day == today ? FontWeight.w700 : FontWeight.w600,
                color: day == today ? Colors.white : p.ink2,
                height: 1,
                tracking: 0,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(
            color: dueDays.contains(day) ? p.neg : Colors.transparent,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }

  String _weekday(String ymd) {
    final List<String> parts = ymd.split('-');
    final DateTime date = DateTime(
      int.tryParse(parts[0]) ?? 2026,
      int.tryParse(parts[1]) ?? 1,
      int.tryParse(parts[2]) ?? 1,
    );
    final int idx = date.weekday % 7; // DateTime: Mon=1 … Sun=7
    return (ar ? kWeekdaysAr : kWeekdaysEn)[idx];
  }
}

/// Two readings of the same data, as screen-level tabs: two labels over a
/// hairline with the accent under the active one. Deliberately not another
/// pill row, so it never competes with the range control below it.
class ModeTabs extends StatelessWidget {
  const ModeTabs({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
  });

  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.ring)),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Text(
                        options[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: MoneyText.base(
                          p,
                          size: 14,
                          w: i == index ? FontWeight.w700 : FontWeight.w500,
                          color: i == index ? p.ink : p.ink3,
                          height: 1.1,
                          tracking: -0.01,
                        ),
                      ),
                    ),
                    Container(
                      height: 2,
                      color: i == index ? kAccent : Colors.transparent,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A segmented control whose cells share the width equally, so a long label
/// can never push the row past the screen. The app's .mt-seg with a track.
class SegmentedControl extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
  });

  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: p.ring),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? kAccent : Colors.transparent,
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        options[i],
                        maxLines: 1,
                        style: MoneyText.base(
                          p,
                          size: 12.5,
                          w: FontWeight.w600,
                          color: i == index ? Colors.white : p.ink2,
                          height: 1,
                          tracking: 0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// .mt-toast - the pill the web app shows after a delete: a check in a tinted
/// circle plus the message, gone after 2.4s. Sits just above the dock.
class ToastPill extends StatelessWidget {
  const ToastPill({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final double safe = bottomInset(context);
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: 104 + safe),
          child: AnimatedOpacity(
            opacity: message.isEmpty ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.88,
              ),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    // A rounded block, not a capsule: a message that has to
                    // wrap two or three lines was being cut at the first one,
                    // so the half that said what went wrong never reached him.
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.ring),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: const Color(0x66030822),
                        blurRadius: 26,
                        spreadRadius: -12,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: p.pos.withValues(alpha: 0.32),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: kAccent,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          message,
                          // Three lines, and it wraps: every message in the app
                          // is read in full at 364pt, not ellipsised.
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 12.5,
                            w: FontWeight.w600,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A field that opens a picker instead of a keyboard: a label, an icon and the
/// value it holds.
///
/// One widget for the entry page and the bill sheet. The bill sheet had its own
/// row-shaped container, which is why its dates read as text boxes that happen
/// to be tappable rather than as pickers - two copies of the same idea, drifting
/// apart. A control that opens something is this widget, everywhere.
class MoneyPickerTile extends StatelessWidget {
  const MoneyPickerTile({
    super.key,
    required this.p,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.height = 48,
  });

  final Palette p;
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        // Part of a text field's tap region: with a keyboard up, a tap here
        // belongs to this control, not to the tap that dismisses the keyboard.
        TextFieldTapRegion(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 15, color: p.ink3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MoneyText.base(
                        p,
                        size: 13,
                        w: FontWeight.w600,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A text field, drawn once.
///
/// The entry page and the bill sheet each had their own copy, and they had
/// drifted: one limited every numeric field to three digits (which is why a
/// bill could not be entered above 999), the other aligned its hint with
/// `hintText` and left the hint on the wrong edge in Arabic. One widget, so the
/// same field on two screens is the same field.
class MoneyTextField extends StatelessWidget {
  const MoneyTextField({
    super.key,
    required this.p,
    required this.label,
    required this.controller,
    required this.type,
    this.hint = '',
    this.digits = 9,
    this.ar = false,
  });

  final Palette p;
  final String label;
  final TextEditingController controller;
  final TextInputType type;
  final String hint;

  /// How many digits a numeric field holds. A day of the month is two; an
  /// amount is not.
  final int digits;

  final bool ar;

  @override
  Widget build(BuildContext context) {
    final bool numeric =
        type == TextInputType.number ||
        type == const TextInputType.numberWithOptions(decimal: true);
    final TextDirection dir = numeric
        ? TextDirection.ltr
        : (ar ? TextDirection.rtl : TextDirection.ltr);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Directionality(
          textDirection: dir,
          child: Stack(
            children: <Widget>[
              TextField(
                controller: controller,
                keyboardType: type,
                textDirection: dir,
                textAlign: numeric || ar ? TextAlign.right : TextAlign.left,
                inputFormatters: numeric
                    ? <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        LengthLimitingTextInputFormatter(digits + 2),
                      ]
                    : null,
                style: MoneyText.base(
                  p,
                  size: 14,
                  w: FontWeight.w600,
                  height: 1.3,
                  tracking: 0,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: p.surface2,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: p.ring),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: p.ring),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: kAccent, width: 1.4),
                  ),
                ),
              ),
              // The hint is drawn here instead of through hintText, so it sits
              // on the same edge as the text he types, in both directions.
              if (hint.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder:
                          (BuildContext _, TextEditingValue v, Widget? __) =>
                              v.text.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Align(
                                    alignment: numeric
                                        ? AlignmentDirectional.centerEnd
                                        : AlignmentDirectional.centerStart,
                                    child: Text(
                                      hint,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: MoneyText.base(
                                        p,
                                        size: 13,
                                        color: p.ink3,
                                        height: 1.3,
                                        tracking: 0,
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}


/// A row of short labels that reflows instead of overflowing.
///
/// At the phone's normal text size this draws exactly as the `Row` it replaced:
/// the children on one line, spaced apart. Turn the system text size up and the
/// children keep their own width and drop onto a second line rather than
/// painting past the edge of the card. At 200% the old rows overflowed by
/// hundreds of pixels on Home, Bills, Budget and Accounts.
class ReflowRow extends StatelessWidget {
  const ReflowRow({
    super.key,
    required this.children,
    this.spacing = 8,
    this.runSpacing = 4,
    this.alignment = WrapAlignment.spaceBetween,
  });

  final List<Widget> children;
  final double spacing;
  final double runSpacing;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: alignment,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing,
      runSpacing: runSpacing,
      children: children,
    );
  }
}

/// The app's biggest figures stop following the system text size at 1.3x.
///
/// A balance at 200% is a number taller than the card that holds it, and the
/// card is fixed. Everything else in the app follows the size the person chose;
/// this is the one exception, and it is the size of the type, not the layout,
/// that gives way.
class DisplayScale extends StatelessWidget {
  const DisplayScale({super.key, required this.child, this.max = 1.3});

  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final double scale = mq.textScaler.scale(100) / 100;
    if (scale <= max) return child;
    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.linear(max)),
      child: child,
    );
  }
}
