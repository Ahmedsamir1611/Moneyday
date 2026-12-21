import 'package:flutter/material.dart';

import '../data/attachments.dart';
import '../design/category_pic.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// What the sheet came back with: the name he typed and the key of the logo he
/// picked, if he picked one.
class CustomBank {
  const CustomBank(this.name, this.pic);
  final String name;
  final String pic;
}

/// A bank that is not in the list: he types the name and, if he wants, picks
/// its logo from his own device. It is stored like any other account - the
/// picture lives in the attachment store, the account keeps the key - so a
/// bank he adds is not a second-class row: he can rename it, change its logo
/// or delete it exactly like the built-in ones.
Future<CustomBank?> showCustomBankSheet({
  required BuildContext context,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  String name = '',
  String pic = '',
}) {
  final TextEditingController typed = TextEditingController(text: name);
  String key = pic;
  return showModalBottomSheet<CustomBank>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // A sheet is a sheet on a desk too: it keeps a reading width and
    // sits in the middle of the window instead of running edge to edge.
    constraints: const BoxConstraints(maxWidth: 560),
    sheetAnimationStyle: kSheetStyle,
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
                      t.otherBank,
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
                              controller: typed,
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
                                hintText: t.newBankNameHint,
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
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () async {
                        if (!canPickPicture) return;
                        final PickedPicture got = await pickPicture();
                        if (!got.ok) return;
                        if (ctx.mounted) setSheet(() => key = got.key);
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
                            if (key.isNotEmpty)
                              StoredPicture(picKey: key, size: 24, radius: 6)
                            else
                              Icon(
                                canPickPicture
                                    ? Icons.image_outlined
                                    : Icons.info_outline_rounded,
                                size: 18,
                                color: p.ink3,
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
                                      : (key.isEmpty ? p.ink : p.accentText),
                                  height: 1.25,
                                  tracking: 0,
                                ),
                              ),
                            ),
                            if (key.isNotEmpty && canPickPicture)
                              GestureDetector(
                                onTap: () => setSheet(() => key = ''),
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
                    GestureDetector(
                      onTap: () {
                        final String clean = typed.text.trim();
                        if (clean.isEmpty) return;
                        Navigator.of(ctx).pop(CustomBank(clean, key));
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kAccent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          t.save,
                          style: MoneyText.base(
                            p,
                            size: 14,
                            w: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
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
                    ),
                  ],
                ),
              ),
            ),
          ),
    ),
  );
}
