import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/attachments.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import 'icon_picker.dart';
import '../i18n/strings.dart';

/// Renaming, moving and deleting a category, opened from the category picker's
/// Edit mode. Every sheet here is the same shape: the rows are at the top, the
/// command buttons are anchored at the bottom inside thumb reach, and nothing
/// destructive happens without a second, explicit tap.
enum _CatAction { rename, move, delete }

Future<void> showCategoryManage({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) async {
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
      child: _panel(
        ctx,
        p,
        Column(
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
            _actionRow(
              p,
              t.rename,
              Icons.drive_file_rename_outline_rounded,
              () => Navigator.of(ctx).pop(_CatAction.rename),
            ),
            _actionRow(
              p,
              t.moveCategory,
              Icons.swap_vert_rounded,
              () => Navigator.of(ctx).pop(_CatAction.move),
            ),
            _actionRow(
              p,
              t.deleteCategory,
              Icons.delete_outline_rounded,
              () => Navigator.of(ctx).pop(_CatAction.delete),
              danger: true,
            ),
            const SizedBox(height: 12),
            _cancelButton(ctx, p, t),
          ],
        ),
      ),
    ),
  );
  if (action == null) return;
  if (!context.mounted) return;
  switch (action) {
    case _CatAction.rename:
      await _renameSheet(
        context: context,
        store: store,
        p: p,
        t: t,
        ar: ar,
        cat: cat,
      );
    case _CatAction.move:
      await _moveSheet(
        context: context,
        store: store,
        p: p,
        t: t,
        ar: ar,
        cat: cat,
      );
    case _CatAction.delete:
      await _deleteSheet(
        context: context,
        store: store,
        p: p,
        t: t,
        ar: ar,
        cat: cat,
      );
  }
}

// ---------------------------------------------------------------- rename

Future<void> _renameSheet({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) async {
  final TextEditingController name = TextEditingController(text: cat.name(ar));
  name.selection = TextSelection(baseOffset: 0, extentOffset: name.text.length);
  final TextEditingController emoji = TextEditingController(text: cat.emoji);
  String pic = cat.pic;
  String icon = cat.icon;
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
              child: _panel(
                ctx,
                p,
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      t.editCategoryTitle,
                      style: MoneyText.base(
                        p,
                        size: 15,
                        w: FontWeight.w700,
                        height: 1.2,
                        tracking: 0,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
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
                        ),
                        const SizedBox(width: 10),
                        // Any character his own keyboard can produce, not a fixed
                        // set. Clearing it brings the icon name back.
                        Container(
                          width: 64,
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.ring),
                          ),
                          child: Center(
                            child: TextField(
                              controller: emoji,
                              textAlign: TextAlign.center,
                              style: MoneyText.base(
                                p,
                                size: 18,
                                w: FontWeight.w600,
                                height: 1.2,
                                tracking: 0,
                              ),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: t.emojiHint,
                                hintStyle: MoneyText.base(
                                  p,
                                  size: 16,
                                  color: p.ink3,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        t.emojiLabel,
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w500,
                          color: p.ink3,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // The mark: the app's own set and every Material glyph,
                    // searched by name, seen at the size it is drawn.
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
                        padding: const EdgeInsets.symmetric(horizontal: 12),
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
                                borderRadius: BorderRadius.circular(9),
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
                                icon.isEmpty ? t.iconBrowse : t.iconName(icon),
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
                    const SizedBox(height: 12),
                    // The picture: chosen on the phone, stored outside the document,
                    // and the category keeps only its key.
                    GestureDetector(
                      onTap: () async {
                        if (!canPickPicture) return;
                        final PickedPicture got = await pickPicture();
                        if (!got.ok) return;
                        await store.setCategoryPicture(cat.id, got.key);
                        if (ctx.mounted) setSheet(() => pic = got.key);
                      },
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
                            Icon(
                              pic.isEmpty
                                  ? Icons.image_outlined
                                  : Icons.check_circle_rounded,
                              size: 18,
                              color: pic.isEmpty ? p.ink3 : p.accentText,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                !canPickPicture
                                    ? t.pictureWebOnly
                                    : (pic.isEmpty
                                          ? t.pictureLabel
                                          : t.pictureSaved),
                                style: MoneyText.base(
                                  p,
                                  size: 12.5,
                                  w: FontWeight.w600,
                                  color: !canPickPicture
                                      ? p.ink3
                                      : (pic.isEmpty ? p.ink : p.accentText),
                                  height: 1.25,
                                  tracking: 0,
                                ),
                              ),
                            ),
                            if (pic.isNotEmpty && canPickPicture)
                              GestureDetector(
                                onTap: () async {
                                  await store.setCategoryPicture(cat.id, '');
                                  if (ctx.mounted) setSheet(() => pic = '');
                                },
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    t.pictureRemove,
                                    style: MoneyText.base(
                                      p,
                                      size: 11.5,
                                      w: FontWeight.w600,
                                      color: p.neg,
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
                    const SizedBox(height: 12),
                    _primaryButton(
                      ctx,
                      p,
                      label: t.save,
                      onTap: () async {
                        await store.editCategory(
                          cat.id,
                          name: name.text,
                          emoji: emoji.text,
                          ar: ar,
                          icon: icon,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                    const SizedBox(height: 8),
                    _cancelButton(ctx, p, t),
                  ],
                ),
              ),
            ),
          ),
    ),
  );
  name.dispose();
  emoji.dispose();
}

/// The edit sheet on its own, for the review hook and for anything that wants
/// to open it without the action sheet in front of it.
Future<void> showCategoryEdit({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) =>
    _renameSheet(context: context, store: store, p: p, t: t, ar: ar, cat: cat);

/// The rename walk on its own, so the category tree in Settings can open it
/// without the three-action sheet in front of it.
Future<void> showCategoryRename({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) =>
    _renameSheet(context: context, store: store, p: p, t: t, ar: ar, cat: cat);

/// The move walk on its own, for the same reason.
Future<void> showCategoryMove({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) => _moveSheet(context: context, store: store, p: p, t: t, ar: ar, cat: cat);

// ------------------------------------------------------------------ move

Future<void> _moveSheet({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) async {
  final List<Category> sibs = store.data.categories
      .where((Category c) => !c.isMain && c.group == cat.group)
      .toList();
  final int idx = sibs.indexWhere((Category c) => c.id == cat.id);
  final bool isIncome = isIncomeTree(store.data.mainOf(cat) ?? cat);
  final List<Category> groups = store.data.categories
      .where((Category g) => g.isMain && isIncomeTree(g) == isIncome)
      .toList();
  await showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (BuildContext ctx) => Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: _panel(
        ctx,
        p,
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${t.moveCategory} · ${cat.name(ar)}',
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
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (idx > 0)
                      _actionRow(
                        p,
                        t.moveUp,
                        Icons.arrow_upward_rounded,
                        () async {
                          await store.moveCategory(cat.id, index: idx - 1);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                    if (idx >= 0 && idx < sibs.length - 1)
                      _actionRow(
                        p,
                        t.moveDown,
                        Icons.arrow_downward_rounded,
                        () async {
                          await store.moveCategory(cat.id, index: idx + 1);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
                      child: Text(
                        t.moveGroupLabel,
                        style: MoneyText.base(
                          p,
                          size: 11,
                          w: FontWeight.w700,
                          color: p.ink3,
                          height: 1.2,
                          tracking: ar ? 0 : 0.06,
                        ),
                      ),
                    ),
                    for (final Category g in groups)
                      _actionRow(
                        p,
                        g.name(ar),
                        g.id == cat.group
                            ? Icons.check_rounded
                            : Icons.folder_outlined,
                        g.id == cat.group
                            ? () => Navigator.of(ctx).pop()
                            : () async {
                                await store.moveCategory(cat.id, group: g.id);
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _cancelButton(ctx, p, t),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- delete

/// The delete walk on its own, for the review hook and for anything that wants
/// to open it without the action sheet in front of it.
Future<void> showCategoryDelete({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) =>
    _deleteSheet(context: context, store: store, p: p, t: t, ar: ar, cat: cat);

Future<void> _deleteSheet({
  required BuildContext context,
  required MoneyStore store,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required Category cat,
}) async {
  // His flow, not a bulk move: every entry on the category is shown on its
  // own and he says where it goes. Nothing is written until the last one has
  // a destination, so backing out halfway leaves the ledger untouched.
  final List<Entry> using =
      store.data.entries.where((Entry e) => e.categoryId == cat.id).toList()
        ..sort(
          (Entry a, Entry b) =>
              '${b.date} ${b.time}'.compareTo('${a.date} ${a.time}'),
        );
  final bool isIncome = isIncomeTree(store.data.mainOf(cat) ?? cat);
  final List<Category> options = store.data.categories
      .where(
        (Category c) =>
            !c.isMain &&
            c.id != cat.id &&
            isIncomeTree(store.data.mainOf(c) ?? c) == isIncome,
      )
      .toList();
  int at = 0;
  final Map<String, String> moves = <String, String>{};
  String picked = '';
  await showModalBottomSheet<void>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (BuildContext ctx) => StatefulBuilder(
      builder: (BuildContext ctx, void Function(void Function()) setSheet) {
        final bool empty = using.isEmpty;
        final Entry? e = empty ? null : using[at];
        final bool last = empty || at == using.length - 1;
        final bool ready = empty || picked.isNotEmpty;
        return Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: _panel(
            ctx,
            p,
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${t.deleteCategory} · ${cat.name(ar)}',
                        style: MoneyText.base(
                          p,
                          size: 15,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    if (!empty)
                      Text(
                        t.deleteWalkProgress(at + 1, using.length),
                        style: MoneyText.base(
                          p,
                          size: 11.5,
                          w: FontWeight.w600,
                          color: p.ink3,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (empty)
                  Text(
                    t.deleteCategoryEmpty,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w500,
                      color: p.ink2,
                      height: 1.35,
                      tracking: 0,
                    ),
                  )
                else ...<Widget>[
                  // The entry he is deciding about, in the shape he reads rows:
                  // merchant first, then date, then the amount.
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.ring),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                e!.merchant.trim().isEmpty
                                    ? cat.name(ar)
                                    : e.merchant,
                                style: MoneyText.base(
                                  p,
                                  size: 13.5,
                                  w: FontWeight.w700,
                                  height: 1.2,
                                  tracking: 0,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${e.date} · ${e.time}',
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
                        Text(
                          localizeDigits(e.amount.toStringAsFixed(2)),
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w700,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 12, 6, 4),
                    child: Text(
                      t.pickForEntry,
                      style: MoneyText.base(
                        p,
                        size: 11,
                        w: FontWeight.w700,
                        color: p.ink3,
                        height: 1.2,
                        tracking: ar ? 0 : 0.06,
                      ),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          for (final Category o in options)
                            _actionRow(
                              p,
                              o.name(ar),
                              o.id == picked
                                  ? Icons.check_rounded
                                  : Icons.label_outline_rounded,
                              () => setSheet(() => picked = o.id),
                              trailing: _groupName(store, o, ar),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _primaryButton(
                  ctx,
                  p,
                  label: empty ? t.delete : (last ? t.delete : t.next),
                  danger: true,
                  enabled: ready,
                  onTap: () async {
                    if (!ready) return;
                    if (empty) {
                      final int n = await store.reassignAndDelete(
                        cat.id,
                        <String, String>{},
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (n < 0) return;
                      return;
                    }
                    moves[e!.id] = picked;
                    if (!last) {
                      setSheet(() {
                        at = at + 1;
                        picked = '';
                      });
                      return;
                    }
                    final int n = await store.reassignAndDelete(cat.id, moves);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (n < 0) return;
                  },
                ),
                const SizedBox(height: 8),
                _cancelButton(ctx, p, t),
              ],
            ),
          ),
        );
      },
    ),
  );
}

// ------------------------------------------------------------------ bits

String _groupName(MoneyStore store, Category c, bool ar) {
  for (final Category g in store.data.categories) {
    if (g.isMain && g.id == c.group) return g.name(ar);
  }
  return '';
}

Widget _panel(BuildContext context, Palette p, Widget child) => Container(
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
  child: child,
);

Widget _actionRow(
  Palette p,
  String label,
  IconData icon,
  VoidCallback onTap, {
  bool danger = false,
  String trailing = '',
}) => GestureDetector(
  onTap: onTap,
  behavior: HitTestBehavior.opaque,
  child: Container(
    height: 50,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: 24,
          child: Center(
            child: Icon(icon, size: 18, color: danger ? p.neg : p.ink2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: MoneyText.base(
              p,
              size: 13.5,
              w: FontWeight.w600,
              color: danger ? p.neg : p.ink,
              height: 1.2,
              tracking: 0,
            ),
          ),
        ),
        if (trailing.isNotEmpty)
          Text(
            trailing,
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
);

Widget _primaryButton(
  BuildContext ctx,
  Palette p, {
  required String label,
  required VoidCallback onTap,
  bool danger = false,
  bool enabled = true,
}) => GestureDetector(
  onTap: enabled ? onTap : null,
  behavior: HitTestBehavior.opaque,
  child: Container(
    height: 48,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: !enabled ? p.surface2 : (danger ? p.neg : kAccent),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      label,
      style: MoneyText.base(
        p,
        size: 14,
        w: FontWeight.w700,
        color: enabled ? Colors.white : p.ink3,
        height: 1.2,
        tracking: 0,
      ),
    ),
  ),
);

Widget _cancelButton(BuildContext ctx, Palette p, MoneyStrings t) =>
    GestureDetector(
      onTap: () => Navigator.of(ctx).pop(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.ring),
        ),
        child: Text(
          t.cancel,
          style: MoneyText.base(
            p,
            size: 13.5,
            w: FontWeight.w700,
            color: p.ink2,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ),
    );
