/// One legal page, opened from the sign-in screen.
///
/// The text is bundled with the app rather than fetched, so both pages open with
/// no connection - the same rule the rest of the app follows. The words live in
/// `legal_text.dart` and are replaced there when the drafted text lands; this
/// file is only the frame: a back arrow, the title, and a scrollable body.
library;

import 'package:flutter/material.dart';

import '../data/legal_text.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

class LegalPage extends StatelessWidget {
  const LegalPage({
    super.key,
    required this.title,
    required this.blocks,
    required this.palette,
    required this.strings,
  });

  final String title;

  /// The document, block by block: headings, paragraphs and bullets.
  final List<LegalBlock> blocks;

  /// Passed in rather than read from the scope: this page is pushed onto the
  /// app's navigator, which sits above the scope, so reading it here would throw
  /// on the very tap that opens the page.
  final Palette palette;
  final MoneyStrings strings;

  @override
  Widget build(BuildContext context) {
    final Palette p = palette;
    final MoneyStrings t = strings;
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: <Widget>[
                    Semantics(
                      button: true,
                      label: t.backLabel,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        behavior: HitTestBehavior.opaque,
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(Icons.arrow_back_rounded, size: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MoneyText.base(
                          p,
                          size: 17,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: -0.02,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    Space.page,
                    4,
                    Space.page,
                    32,
                  ),
                  // A measure a person can read: on a desk the page keeps to a
                  // column instead of running the width of the window.
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final LegalBlock b in blocks)
                        if (b.kind == 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 18, bottom: 6),
                            child: Text(
                              b.text,
                              style: MoneyText.base(
                                p,
                                size: 14,
                                w: FontWeight.w700,
                                height: 1.3,
                                tracking: -0.01,
                              ),
                            ),
                          )
                        else if (b.kind == 2 || b.kind == 4)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Padding(
                                  padding: const EdgeInsets.only(top: 7, right: 8),
                                  child: Container(
                                    width: 3,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: p.ink3,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _sentence(
                                    p,
                                    b,
                                    size: 13,
                                    color: p.ink2,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _sentence(
                              p,
                              b,
                              size: 13,
                              color: p.ink2,
                              height: 1.6,
                            ),
                          ),
                      ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One paragraph or bullet, with its lead-in set bold when it has one.
  ///
  /// The documents name a thing and then explain it - "**Your account.** When
  /// you create one..." - and that weight is the hierarchy of the page. It is
  /// one Text.rich rather than two Texts so the sentence wraps as a paragraph
  /// and the bold part sits inside the same line in either direction.
  static Widget _sentence(
    Palette p,
    LegalBlock b, {
    required double size,
    required Color color,
    required double height,
  }) {
    final TextStyle body = MoneyText.base(
      p,
      size: size,
      color: color,
      height: height,
      tracking: 0,
    );
    if (b.lead.isEmpty) return Text(b.text, style: body);
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: b.lead,
            style: MoneyText.base(
              p,
              size: size,
              color: p.ink,
              w: FontWeight.w700,
              height: height,
              tracking: 0,
            ),
          ),
          TextSpan(text: ' ${b.text}'),
        ],
      ),
      style: body,
    );
  }
}
