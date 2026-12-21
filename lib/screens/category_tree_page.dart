import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../design/account_state.dart';
import '../design/category_pic.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'category_manage.dart';
import 'icon_picker.dart';

/// Every category he has, as a tree he can read, with the icon on each row.
/// It lives in Settings because that is where he asked to find it.
Future<void> showCategoryTree(BuildContext context, MoneyStore store) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => CategoryTreePage(store: store),
    ),
  );
}

class CategoryTreePage extends StatefulWidget {
  const CategoryTreePage({super.key, required this.store});
  final MoneyStore store;

  @override
  State<CategoryTreePage> createState() => _CategoryTreePageState();
}

class _CategoryTreePageState extends State<CategoryTreePage> {
  MoneyStore get store => widget.store;

  /// Which parents are open. A parent starts closed: the list is short until he
  /// asks for one, and the state holds while he works on this screen.
  final Set<String> _open = <String>{};

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext ctx, Widget? _) {
        final Palette palette = store.lightTheme ? Palette.light : Palette.dark;
        final MoneyStrings strings = MoneyStrings(store.uiLang);
        return Directionality(
          textDirection: strings.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CanvasBackground(
              spec: palette.canvasSpec,
              child: MoneyScope(
                palette: palette,
                strings: strings,
                rtl: strings.ar,
                store: store,
                child: _body(palette, strings, context),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(Palette p, MoneyStrings t, BuildContext context) {
    // The tree is the account's rows; until they answer the page is its shape.
    if (accountPending(store)) {
      return SingleChildScrollView(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 10,
          bottom: 28 + bottomInset(context),
        ),
        child: AccountPending(
          store: store,
          p: p,
          t: t,
          kind: SkeletonKind.categories,
        ),
      );
    }
    final bool ar = t.ar;
    // The spending tree first, then the income tree: the same order the rest
    // of the app walks the categories in.
    final List<Category> mains = <Category>[
      ...store.data.mainCategories,
      if (store.data.categoryOf('income') != null)
        store.data.categoryOf('income')!,
    ];
    return ListView(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        MediaQuery.of(context).padding.top + 10,
        Space.page,
        28 + bottomInset(context),
      ),
      children: <Widget>[
        Row(
          children: <Widget>[
            Semantics(
              button: true,
              label: t.backLabel,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface2,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.ring),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: p.ink2,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              t.categoriesTitle,
              style: MoneyText.base(
                p,
                size: 16,
                w: FontWeight.w700,
                height: 1.2,
                tracking: -0.01,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            t.categoriesSub,
            style: MoneyText.base(
              p,
              size: 12,
              color: p.ink3,
              height: 1.45,
              tracking: 0,
            ),
          ),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: () => _addSheet(p, t, ar),
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.accentWash,
              borderRadius: BorderRadius.circular(Radii.control),
              border: Border.all(color: kAccent.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.add_rounded, size: 18, color: p.accentText),
                const SizedBox(width: 6),
                Text(
                  t.addCategoryAction,
                  style: MoneyText.base(
                    p,
                    size: 13.5,
                    w: FontWeight.w700,
                    color: p.accentText,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (mains.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(
              t.noCategoriesYet,
              style: MoneyText.base(
                p,
                size: 12.5,
                color: p.ink2,
                height: 1.35,
                tracking: 0,
              ),
            ),
          )
        else
          for (final Category main in mains) ...<Widget>[
            _row(
              p,
              t,
              ar,
              main,
              isChild: false,
              open: _open.contains(main.id),
              onToggle: () => setState(() {
                if (!_open.remove(main.id)) _open.add(main.id);
              }),
            ),
            if (_open.contains(main.id))
              for (final Category kid in store.data.childrenOf(main.id))
                _row(p, t, ar, kid, isChild: true),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  /// One category. The icon sits in its own tile so the tree reads as a list of
  /// marks, not a list of words.
  Widget _row(
    Palette p,
    MoneyStrings t,
    bool ar,
    Category cat, {
    required bool isChild,
    bool open = false,
    VoidCallback? onToggle,
  }) {
    final int kids = store.data.childrenOf(cat.id).length;
    final String mark = cat.emoji.isNotEmpty
        ? cat.emoji
        : (cat.icon.isNotEmpty ? cat.icon : cat.en);
    return GestureDetector(
      onTap: () => _manage(p, t, ar, cat),
      // Holding the row opens the same three actions, so he does not have to
      // find the chevron. A long press never also fires the tap.
      onLongPress: () => _manage(p, t, ar, cat),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: EdgeInsets.only(
          bottom: 8,
          left: isChild && !ar ? 26 : 0,
          right: isChild && ar ? 26 : 0,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.ring),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isChild ? p.surface : p.accentWash,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.ring),
              ),
              child: cat.pic.isNotEmpty
                  ? StoredPicture(picKey: cat.pic, size: 26, radius: 8)
                  : cat.emoji.isNotEmpty
                  ? Text(
                      mark,
                      style: MoneyText.base(
                        p,
                        size: 16,
                        w: FontWeight.w600,
                        height: 1.1,
                        tracking: 0,
                      ),
                    )
                  : Icon(
                      categoryIcon(cat.icon, categoryId: cat.id),
                      size: 18,
                      color: isChild ? p.ink2 : p.accentText,
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    cat.name(ar),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: isChild ? FontWeight.w500 : FontWeight.w700,
                      color: p.ink,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  if (!isChild && kids > 0) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      t.childCount(kids),
                      style: MoneyText.base(
                        p,
                        size: 10.5,
                        color: p.ink3,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // The arrow is its own target, big enough to hit, and its tap never
            // reaches the row underneath.
            if (!isChild && kids > 0)
              GestureDetector(
                onTap: onToggle,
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
              )
            else
              SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Icon(
                    ar
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: 18,
                    color: p.ink3,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The three things he already designed, in the order he uses them.
  Future<void> _manage(Palette p, MoneyStrings t, bool ar, Category cat) async {
    final _CatAction? action = await showModalBottomSheet<_CatAction>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // A sheet is a sheet on a desk too: it keeps a reading width and
      // sits in the middle of the window instead of running edge to edge.
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (BuildContext ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            Space.page,
            16,
            Space.page,
            16 + bottomInset(ctx),
          ),
          decoration: BoxDecoration(
            color: p.surface,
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
                cat.name(ar),
                style: MoneyText.base(
                  p,
                  size: 15,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 10),
              _action(
                ctx,
                p,
                t,
                Icons.palette_outlined,
                t.rename,
                _CatAction.rename,
              ),
              _action(
                ctx,
                p,
                t,
                Icons.swap_vert_rounded,
                t.moveCategory,
                _CatAction.move,
              ),
              _action(
                ctx,
                p,
                t,
                Icons.delete_outline_rounded,
                t.deleteCategory,
                _CatAction.delete,
                danger: true,
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => Navigator.of(ctx).pop(),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.ring),
                  ),
                  child: Text(
                    t.cancel,
                    style: MoneyText.base(
                      p,
                      size: 13,
                      w: FontWeight.w600,
                      color: p.ink2,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _CatAction.rename:
        await showCategoryRename(
          context: context,
          store: store,
          p: p,
          t: t,
          ar: ar,
          cat: cat,
        );
      case _CatAction.move:
        await showCategoryMove(
          context: context,
          store: store,
          p: p,
          t: t,
          ar: ar,
          cat: cat,
        );
      case _CatAction.delete:
        await showCategoryDelete(
          context: context,
          store: store,
          p: p,
          t: t,
          ar: ar,
          cat: cat,
        );
    }
  }

  Widget _action(
    BuildContext ctx,
    Palette p,
    MoneyStrings t,
    IconData icon,
    String label,
    _CatAction value, {
    bool danger = false,
  }) {
    return GestureDetector(
      onTap: () => Navigator.of(ctx).pop(value),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 17, color: danger ? p.neg : p.ink2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: MoneyText.base(
                  p,
                  size: 13,
                  w: FontWeight.w600,
                  color: danger ? p.neg : p.ink,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A category made from here takes its name, its parent and its icon in one
  /// pass, and the icon is the same set the entry picker offers.
  Future<void> _addSheet(Palette p, MoneyStrings t, bool ar) async {
    final TextEditingController name = TextEditingController();
    final List<Category> parents = <Category>[
      ...store.data.mainCategories,
      if (store.data.categoryOf('income') != null)
        store.data.categoryOf('income')!,
    ];
    String parent = parents.isEmpty ? '' : parents.first.id;
    String icon = '';
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // A sheet is a sheet on a desk too: it keeps a reading width and
      // sits in the middle of the window instead of running edge to edge.
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setSheet) =>
            Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Directionality(
                textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    Space.page,
                    14,
                    Space.page,
                    14 + bottomInset(ctx),
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(Radii.panel),
                    ),
                    border: Border.all(color: p.ring),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                t.newCategory,
                                style: MoneyText.base(
                                  p,
                                  size: 15,
                                  w: FontWeight.w700,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: p.surface2,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: p.ring),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: TextField(
                                        controller: name,
                                        autofocus: true,
                                        style: MoneyText.base(
                                          p,
                                          size: 14,
                                          w: FontWeight.w600,
                                          height: 1.2,
                                          tracking: 0,
                                        ),
                                        decoration: InputDecoration(
                                          isCollapsed: true,
                                          border: InputBorder.none,
                                          hintText: t.newCategoryHint,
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
                              const SizedBox(height: 12),
                              Text(t.parentLabel, style: MoneyText.label(p)),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  for (final Category g in parents)
                                    GestureDetector(
                                      onTap: () =>
                                          setSheet(() => parent = g.id),
                                      behavior: HitTestBehavior.opaque,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: parent == g.id
                                              ? p.accentWash
                                              : p.surface2,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: parent == g.id
                                                ? kAccent
                                                : p.ring,
                                          ),
                                        ),
                                        child: Text(
                                          g.name(ar),
                                          style: MoneyText.base(
                                            p,
                                            size: 12,
                                            w: FontWeight.w600,
                                            color: parent == g.id
                                                ? p.accentText
                                                : p.ink2,
                                            height: 1.2,
                                            tracking: 0,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(t.pickIcon, style: MoneyText.label(p)),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: () async {
                                  final String? picked = await showIconPicker(
                                    context: context,
                                    p: p,
                                    t: t,
                                    ar: ar,
                                    current: icon,
                                  );
                                  if (picked == null) return;
                                  setSheet(() => icon = picked);
                                },
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.surface2,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: p.ring),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 34,
                                        height: 34,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: p.accentWash,
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                        ),
                                        child: Icon(
                                          categoryIcon(icon),
                                          size: 18,
                                          color: p.accentText,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          icon.isEmpty
                                              ? t.iconBrowse
                                              : t.iconName(icon),
                                          style: MoneyText.base(
                                            p,
                                            size: 12.5,
                                            w: FontWeight.w600,
                                            color: p.ink,
                                            height: 1.2,
                                            tracking: 0,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        ar
                                            ? Icons.chevron_left_rounded
                                            : Icons.chevron_right_rounded,
                                        size: 18,
                                        color: p.ink3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () async {
                          final Category? made = await store.addCategory(
                            name.text,
                            parent: parent,
                            icon: icon,
                          );
                          if (!ctx.mounted) return;
                          if (made == null) return;
                          Navigator.of(ctx).pop();
                          store.showToast(t.categoryAdded);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: kAccent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            t.save,
                            style: MoneyText.base(
                              p,
                              size: 13.5,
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
              ),
            ),
      ),
    );
    name.dispose();
  }
}

enum _CatAction { rename, move, delete }
