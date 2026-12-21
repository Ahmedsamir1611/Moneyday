/// The category tree, as a sheet, drawn once.
///
/// The entry page and the bill sheet both file a row against a category, and
/// the bill sheet had its own short flat list while the entry page had the
/// whole tree with search and the ability to add one. Two lists that were
/// meant to be the same list. This is the one: the entry page calls it, and so
/// does the bill sheet, so a category can never be reachable on one screen and
/// missing on the other.
library;

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../design/category_pic.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'category_manage.dart';

/// Opens the tree and answers with the category he picked, or null.
Future<String?> showCategoryPickerSheet(
  BuildContext context, {
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required bool income,
  required String selectedId,
  String? suggestedId,
}) {
  return showModalBottomSheet<String>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    sheetAnimationStyle: kSheetStyle,
    builder: (BuildContext context) => CategoryPickerSheet(
      store: store,
      p: p,
      t: t,
      ar: ar,
      income: income,
      selectedId: selectedId,
      suggestedId: suggestedId,
    ),
  );
}

/// The sheet itself. It holds its own search, its own open groups and its own
/// edit mode: the page behind it cannot rebuild inside a modal route.
class CategoryPickerSheet extends StatefulWidget {
  const CategoryPickerSheet({
    super.key,
    required this.store,
    required this.p,
    required this.t,
    required this.ar,
    required this.income,
    required this.selectedId,
    this.suggestedId,
  });

  final MoneyStore store;
  final Palette p;
  final MoneyStrings t;
  final bool ar;

  /// Which tree: spending or income.
  final bool income;

  /// What is chosen now, so the row can be marked.
  final String selectedId;

  /// A category his own history points at. Drawn as a suggestion, never as a
  /// choice he made.
  final String? suggestedId;

  @override
  State<CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<CategoryPickerSheet> {
  final TextEditingController _search = TextEditingController();
  final ValueNotifier<String> _query = ValueNotifier<String>('');
  final Set<String> _openCats = <String>{};
  bool _managing = false;

  @override
  void dispose() {
    _search.dispose();
    _query.dispose();
    super.dispose();
  }

  Category? get _suggested {
    final String id = widget.suggestedId ?? '';
    if (id.isEmpty) return null;
    for (final Category c in widget.store.data.categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final MoneyStrings t = widget.t;
    final bool ar = widget.ar;
    final Category? suggested = _suggested;
    return MoneyScope(
                palette: p,
                strings: t,
                rtl: ar,
                store: widget.store,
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
                        Row(
                          children: <Widget>[
                            Text(
                              t.category,
                              style: MoneyText.base(
                                p,
                                size: 15,
                                w: FontWeight.w700,
                                height: 1.2,
                                tracking: 0,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (suggested != null) ...<Widget>[
                          // A suggestion is drawn differently from a choice, so it can
                          // never be mistaken for one he made.
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(suggested.id),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              decoration: BoxDecoration(
                                color: kAccent.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.accentLine),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 16,
                                    color: p.accentText,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          t.suggestedLabel,
                                          style: MoneyText.label(p),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${suggested.name(ar)}  ·  ${t.suggestedBecause}',
                                          style: MoneyText.base(
                                            p,
                                            size: 12.5,
                                            w: FontWeight.w600,
                                            color: p.accentText,
                                            height: 1.25,
                                            tracking: 0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.ring),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: p.ink3,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _search,
                                  style: MoneyText.base(
                                    p,
                                    size: 13.5,
                                    w: FontWeight.w600,
                                    height: 1.2,
                                    tracking: 0,
                                  ),
                                  onChanged: (String v) => _query.value = v,
                                  decoration: InputDecoration(
                                    isCollapsed: true,
                                    border: InputBorder.none,
                                    hintText: t.search,
                                    hintStyle: MoneyText.base(
                                      p,
                                      size: 13,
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
                        const SizedBox(height: 8),
                        Flexible(
                          child: ValueListenableBuilder<String>(
                            valueListenable: _query,
                            builder: (BuildContext vcontext, String q, Widget? _) =>
                                ListView(
                                  shrinkWrap: true,
                                  children: <Widget>[
                                    ..._categoryRows(
                                      p,
                                      t,
                                      ar,
                                      q,
                                      context,
                                      managing: _managing,
                                      onChanged: () => setState(() {}),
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

  List<Widget> _categoryRows(
    Palette p,
    MoneyStrings t,
    bool ar,
    String query,
    BuildContext context, {
    bool managing = false,
    VoidCallback? onChanged,
  }) {
    final bool income = widget.income;
    final String q = query.trim();
    final List<Widget> rows = <Widget>[];
    for (final Category main in widget.store.data.categories) {
      if (!main.isMain) continue;
      if (isIncomeTree(main) != income) continue;
      final List<Category> kids = widget.store.data.childrenOf(main.id);
      final List<Category> shown = q.isEmpty
          ? kids
          : kids
                .where(
                  (Category c) =>
                      c.en.toLowerCase().contains(q.toLowerCase()) ||
                      c.ar.contains(q),
                )
                .toList();
      if (q.isEmpty) {
        // The parent is a row he can pick, with a 40x40 arrow that opens and
        // closes the sub-categories underneath it. The arrow's tap never
        // reaches the row.
        final bool open = _openCats.contains(main.id);
        final bool onMain = main.id == widget.selectedId;
        rows.add(
          GestureDetector(
            // A parent row opens its own sub-categories in place. It used to
            // select the parent and close the sheet, which left the field
            // reading "Choose a category" because a parent is not a leaf he can
            // file into - and anyone who did not find the arrow could not
            // record an expense at all.
            onTap: () {
              setState(() {
                if (!_openCats.remove(main.id)) _openCats.add(main.id);
              });
              onChanged?.call();
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 8, 10),
              decoration: BoxDecoration(
                // The same card as the Categories screen in Settings: the tile
                // carrying the group's icon, the name, the count underneath,
                // and the chevron on the edge. He could not tell the two
                // levels apart because this row had none of that.
                color: p.surface,
                borderRadius: BorderRadius.circular(Radii.panel),
                border: Border.all(color: onMain ? kAccent : p.ring),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: onMain
                          ? kAccent.withValues(alpha: 0.18)
                          : p.surface2,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _catGlyph(
                      p,
                      main,
                      color: onMain ? p.accentText : p.ink2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          main.name(ar),
                          style: MoneyText.base(
                            p,
                            size: 14,
                            w: FontWeight.w700,
                            color: onMain ? p.accentText : p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.childCount(kids.length),
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w500,
                            color: p.ink3,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (kids.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          if (!_openCats.remove(main.id))
                            _openCats.add(main.id);
                        });
                        onChanged?.call();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        child: AnimatedRotation(
                          turns: open ? 0.25 : 0,
                          duration: const Duration(milliseconds: 160),
                          child: Icon(
                            ar
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            size: 18,
                            color: p.ink3,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        if (!open) continue;
      }
      if (shown.isEmpty) continue;
      for (final Category c in shown) {
        final bool on = c.id == widget.selectedId;
        rows.add(
          GestureDetector(
            onTap: _managing
                ? () async {
                    await showCategoryManage(
                      context: context,
                      store: widget.store,
                      p: p,
                      t: t,
                      ar: ar,
                      cat: c,
                    );
                    onChanged?.call();
                  }
                : () => Navigator.of(context).pop(c.id),
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: q.isEmpty ? 46 : 54,
              // Under its group, and visibly under it: the children are
              // indented past the tile so the parent card reads as the heading
              // of what follows rather than as another row beside them.
              padding: EdgeInsetsDirectional.only(
                start: q.isEmpty ? 62 : 6,
                end: 6,
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    child: Center(
                      child: _catGlyph(p, c, color: on ? p.accentText : p.ink2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          c.name(ar),
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: on ? FontWeight.w700 : FontWeight.w600,
                            color: on ? p.accentText : p.ink,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                        if (q.isNotEmpty)
                          Text(
                            main.name(ar),
                            style: MoneyText.base(
                              p,
                              size: 11.5,
                              w: FontWeight.w500,
                              color: p.ink3,
                              height: 1.2,
                              tracking: 0,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_managing)
                    Icon(Icons.edit_outlined, size: 17, color: p.ink3)
                  else if (on)
                    Icon(Icons.check_rounded, size: 18, color: p.accentText),
                ],
              ),
            ),
          ),
        );
      }
    }
    return rows;
  }

  Widget _catGlyph(Palette p, Category c, {double size = 19, Color? color}) {
    // A picture he chose, then an emoji, then the built-in icon.
    return CategoryMark(
      category: c,
      size: size,
      color: color ?? p.ink2,
      iconFor: categoryIcon,
    );
  }
}
