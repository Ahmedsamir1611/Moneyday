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
                    GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.arrow_back_rounded, size: 22),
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
                        else if (b.kind == 2)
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
                                  child: Text(
                                    b.text,
                                    style: MoneyText.base(
                                      p,
                                      size: 13,
                                      color: p.ink2,
                                      height: 1.6,
                                      tracking: 0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              b.text,
                              style: MoneyText.base(
                                p,
                                size: 13,
                                color: p.ink2,
                                height: 1.6,
                                tracking: 0,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
