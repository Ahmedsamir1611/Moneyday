import 'package:flutter/material.dart';

import '../data/report_excel.dart';
import '../data/report_pdf.dart';
import '../data/store.dart';
import '../data/text_save.dart';
import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';

/// Below this width the vertical dock gives way to the phone's bottom bar, and
/// every screen falls back to a single column.
const double kWebDockSwitch = 900;

/// Where a screen stops being one column and becomes a grid. A little above the
/// dock switch, so the two never change in the same frame.
const double kWebGridSwitch = 1120;

/// The widest the content gets. Above this the page stops growing and centres,
/// which is what keeps a 27" screen from turning every card into a banner.
const double kWebMaxContent = 1360;

/// What the floating dock takes on the leading edge, content included.
const double kWebDockBand = 124;

/// The page's own side gutter.
const double kWebGutter = 32;

/// The header that sits above every screen: the brand, the cycle, the profile.
class WebHeader extends StatelessWidget {
  const WebHeader({
    super.key,
    required this.monthLabel,
    this.onPrev,
    this.onNext,
    this.actions = const <Widget>[],
    this.showPrivacy = true,
  });

  final String monthLabel;
  final bool showPrivacy;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool tight = c.maxWidth < 620;
        // The name keeps its own room instead of splitting the slack with the
        // gap before the actions. Sharing it meant half of a narrow header,
        // and at 320 points that was "Money…" where the app's own name should
        // be. It is capped here, and scaled down only if the cap is ever
        // smaller than the word itself.
        final double brandMax = tight ? 104 : 200;
        return Row(
          children: <Widget>[
            const BrandMark(size: 30),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: brandMax),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Moneyday',
                  maxLines: 1,
                  softWrap: false,
                  style: MoneyText.base(
                    p,
                    size: 15.5,
                    w: FontWeight.w600,
                    height: 1.2,
                    tracking: -0.01,
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (monthLabel.isNotEmpty && !tight)
              SizedBox(
                width: 250,
                child: MonthBar(
                  label: monthLabel,
                  onPrev: onPrev,
                  onNext: onNext,
                ),
              ),
            for (final Widget a in actions) ...<Widget>[
              const SizedBox(width: 8),
              a,
            ],
            const SizedBox(width: 8),
            if (!tight) const WebNameChip(),
            const WebExportButton(),
            // The eye, in the same place it holds in the app: the last control
            // before the avatar.
            // The assistant, where he asked for it: in the header, beside the
            // avatar, on every screen of the web too.
            const AssistantButton(),
            const SizedBox(width: 8),
            if (showPrivacy) ...<Widget>[
              const PrivacyButton(),
              const SizedBox(width: 8),
            ],
            const ProfileButton(),
          ],
        );
      },
    );
  }
}

/// One screen on the web: the header, the screen's own title row, and whatever
/// the screen puts under it. It scrolls itself; the shell never scrolls.
class WebPage extends StatelessWidget {
  const WebPage({
    super.key,
    required this.monthLabel,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    required this.children,
    this.onPrev,
    this.onNext,
    this.headerActions = const <Widget>[],
    this.showPrivacy = true,
  });

  final String monthLabel;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final List<Widget> headerActions;

  /// False on Home, where the eye sits on the balance card instead.
  final bool showPrivacy;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool wide = c.maxWidth >= kWebDockSwitch;
        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.only(
            start: wide ? kWebDockBand : 18,
            end: wide ? kWebGutter : 18,
            top: 22,
            // The narrow layout carries the dock and the floating add button at
            // the foot: the last row has to come up clear of both, so nothing
            // stays under the button at the end of the scroll. 250 rather than
            // 210: the button's own top edge sits 146 from the bottom, and the
            // extra room is what keeps the last card (Analysis's Net row) from
            // ending level with it on a page that scrolls only a little.
            bottom: wide ? 40 : 250,
          ),
          child: Align(
            alignment: AlignmentDirectional.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kWebMaxContent),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  WebHeader(
                    monthLabel: monthLabel,
                    onPrev: onPrev,
                    onNext: onNext,
                    actions: headerActions,
                    showPrivacy: showPrivacy,
                  ),
                  const SizedBox(height: 22),
                  LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints tc) {
                      final bool stack = tc.maxWidth < 720 && actions.isNotEmpty;
                      final Widget heading = Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MoneyText.base(
                                p,
                                size: 26,
                                w: FontWeight.w600,
                                height: 1.15,
                                tracking: -0.025,
                              ),
                            ),
                          ),
                          if (subtitle != null) ...<Widget>[
                            const SizedBox(width: 12),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MoneyText.base(
                                    p,
                                    size: 12.5,
                                    color: p.ink3,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                      final Widget controls = Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (final Widget a in actions) ...<Widget>[
                            const SizedBox(width: 8),
                            a,
                          ],
                        ],
                      );
                      if (stack) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            heading,
                            const SizedBox(height: 12),
                            Wrap(spacing: 8, runSpacing: 8, children: actions),
                          ],
                        );
                      }
                      // The heading takes what it needs and the controls hold
                      // the trailing edge: a title never floats in the middle
                      // of its own row.
                      return Row(
                        children: <Widget>[
                          Expanded(child: heading),
                          controls,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  ...children,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A card on the web: a title row and its content, on the same surface the
/// phone's sections sit on, with the same hairline edge.
class WebCard extends StatelessWidget {
  const WebCard({
    super.key,
    required this.title,
    required this.child,
    this.link,
    this.onLink,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 18),
  });

  final String title;
  final Widget child;
  final String? link;
  final VoidCallback? onLink;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.rim),
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHead(title: title, link: link, onTap: onLink),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// The plain card, no title: for a strip that carries its own labels.
/// One figure in a page's summary row: a small label and the number under it.
class WebFigure {
  const WebFigure({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;
}

/// The summary row of a page.
///
/// Three across when the window is wide enough for three numbers to be read in
/// full, one under the other when it is not. A figure cut to an ellipsis is not
/// a smaller figure, it is a missing one: at 320 points the three-across row
/// was drawing Spent and Balance as a single dot.
class WebFigures extends StatelessWidget {
  const WebFigures({super.key, required this.items});

  final List<WebFigure> items;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final TextStyle label = MoneyText.base(
      p,
      size: 10.5,
      w: FontWeight.w600,
      color: p.ink3,
      height: 1.2,
      tracking: 0.08,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        if (c.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < items.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 8),
                WebPanel(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          items[i].label.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: label,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        items[i].value,
                        maxLines: 1,
                        softWrap: false,
                        style: MoneyText.base(
                          p,
                          size: 17,
                          w: FontWeight.w600,
                          color: items[i].color,
                          height: 1.15,
                          tracking: -0.01,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }
        // The figures share one height, and that height has to come from the
        // tallest of them. A Row that stretches its children asks each of them
        // for an infinite height instead, and the page sits inside a scroll
        // view where nothing bounds it: the layout asserts, the whole page
        // stops laying out, and the screen comes up empty with every row still
        // present in the accessibility tree and nothing on it in pixels. That
        // is what a laptop width showed on Activity.
        return IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < items.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: WebPanel(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        items[i].label.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: label,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        items[i].value,
                        maxLines: 1,
                        softWrap: false,
                        style: MoneyText.base(
                          p,
                          size: 19,
                          w: FontWeight.w600,
                          color: items[i].color,
                          height: 1.15,
                          tracking: -0.01,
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
      },
    );
  }
}

class WebPanel extends StatelessWidget {
  const WebPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 14),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.rim),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// A quiet line of text in the card's own words, used wherever a section has
/// nothing to show yet.
class WebNote extends StatelessWidget {
  const WebNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Text(
      text,
      style: MoneyText.base(p, size: 12.5, color: p.ink3, height: 1.45, tracking: 0),
    );
  }
}

/// Who he is, as the mock-up showed him: the name beside the avatar on a wide
/// window. On a narrow one the avatar carries it alone, because two of the
/// same thing in a 364pt header is one too many.
class WebNameChip extends StatelessWidget {
  const WebNameChip({super.key});

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final String name = (scope.store.data.settings.name).trim();
    if (name.isEmpty) return const SizedBox.shrink();
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: MoneyText.base(
        p,
        size: 12.5,
        w: FontWeight.w600,
        color: p.ink2,
        height: 1.2,
        tracking: 0,
      ),
    );
  }
}

/// Export, in the header where the mock-up had it: the same two files the app
/// makes in Settings -> Reports, handed to the browser's own download.
class WebExportButton extends StatelessWidget {
  const WebExportButton({super.key});

  Future<void> _run(BuildContext context, bool pdf) async {
    final MoneyScope scope = MoneyScope.of(context);
    final MoneyStore store = scope.store;
    final MoneyStrings t = scope.strings;
    final String month = store.data.month;
    final String filename =
        'moneyday-report-$month.${pdf ? 'pdf' : 'xlsx'}';
    final List<int> bytes = pdf
        ? await reportPdf(store.data, ar: t.ar)
        : reportWorkbook(store.data, ar: t.ar);
    // A masked screen must never export a masked file: the report is built from
    // the data, not from what the page is drawing.
    final String path = await saveBytes(filename, bytes);
    store.showToast(path.isEmpty ? filename : '$filename');
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    final MoneyStrings t = MoneyScope.of(context).strings;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) => PopupMenuButton<int>(
        tooltip: t.reportExcel,
        position: PopupMenuPosition.under,
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.ring),
        ),
        onSelected: (int i) => _run(context, i == 1),
        itemBuilder: (BuildContext context) => <PopupMenuEntry<int>>[
          PopupMenuItem<int>(
            value: 0,
            child: Text(
              t.reportExcel,
              style: MoneyText.base(p, size: 13, height: 1.2, tracking: 0),
            ),
          ),
          PopupMenuItem<int>(
            value: 1,
            child: Text(
              t.reportPdf,
              style: MoneyText.base(p, size: 13, height: 1.2, tracking: 0),
            ),
          ),
        ],
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.ring),
          ),
          child: Text(
            t.reportExport,
            style: MoneyText.base(
              p,
              size: 12.5,
              w: FontWeight.w600,
              color: p.ink2,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ),
      ),
    );
  }
}
