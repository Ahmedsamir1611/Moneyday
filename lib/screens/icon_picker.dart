import 'package:flutter/material.dart';

import '../data/icon_set.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The words he might type in Arabic for a mark, mapped to the English names
/// the font uses. The font has no Arabic names, so this is the bridge; a word
/// that is not here still finds its icon by the English name.
const Map<String, List<String>> _arabicAliases = <String, List<String>>{
  'أكل': <String>['restaurant', 'food', 'dining'],
  'اكل': <String>['restaurant', 'food', 'dining'],
  'مطعم': <String>['restaurant'],
  'قهوة': <String>['coffee'],
  'بقالة': <String>['shopping', 'cart', 'basket'],
  'سوبر': <String>['shopping', 'cart'],
  'مواصلات': <String>['car', 'bus', 'transport'],
  'عربية': <String>['car'],
  'بنزين': <String>['gas', 'fuel'],
  'تاكسي': <String>['taxi'],
  'بيت': <String>['house', 'home', 'apartment'],
  'ايجار': <String>['apartment', 'house'],
  'كهرباء': <String>['bolt', 'electric'],
  'مياه': <String>['water', 'droplet'],
  'نت': <String>['wifi'],
  'انترنت': <String>['wifi'],
  'تليفون': <String>['phone', 'smartphone'],
  'موبايل': <String>['smartphone', 'phone'],
  'صحة': <String>['health', 'medical'],
  'دكتور': <String>['medical', 'doctor'],
  'دوا': <String>['medication', 'pill'],
  'صيدلية': <String>['medication', 'local_pharmacy'],
  'رياضة': <String>['fitness', 'gym', 'sports'],
  'جيم': <String>['fitness', 'gym'],
  'ملابس': <String>['checkroom', 'apparel', 'shirt'],
  'جزمة': <String>['shoe', 'steps'],
  'تعليم': <String>['school', 'education'],
  'مدرسة': <String>['school'],
  'كتب': <String>['book'],
  'سفر': <String>['flight', 'travel', 'luggage'],
  'طيران': <String>['flight'],
  'فندق': <String>['hotel', 'bed'],
  'هدية': <String>['gift', 'redeem'],
  'هدايا': <String>['gift', 'redeem'],
  'فلوس': <String>['payments', 'money', 'wallet'],
  'بنك': <String>['account_balance', 'bank'],
  'شغل': <String>['work', 'briefcase'],
  'حيوانات': <String>['pets'],
  'قطة': <String>['pets'],
  'سينما': <String>['movie', 'film'],
  'هدوم': <String>['checkroom', 'apparel'],
  'اطفال': <String>['child', 'toys'],
  'مكياج': <String>['cosmetics', 'brush'],
  'حلاق': <String>['cut', 'scissors'],
  'صدقة': <String>['volunteer', 'favorite'],
  'جمعية': <String>['groups', 'people'],
};

/// The Arabic name of a glyph, from the word list above: the first Arabic word
/// whose glyph list contains this name. A glyph with no Arabic word keeps its
/// English name, because an invented translation is worse than a name he can
/// still read.
String? _arabicLabelFor(String name) {
  for (final MapEntry<String, List<String>> e in _arabicAliases.entries) {
    if (e.value.contains(name)) return e.key;
  }
  return null;
}

/// What is written under an icon, and what searching matches.
String iconLabel(String id, {required bool ar}) {
  final String name = id.startsWith('md:') ? id.substring(3) : id;
  final String english = name.replaceAll('_', ' ');
  if (!ar) return english;
  return _arabicLabelFor(name) ?? english;
}

/// One icon picker for the whole app: search by name, see the mark at the size
/// it is actually drawn, tap to set. Returns the id to store, or null if he
/// closed it without choosing.
Future<String?> showIconPicker({
  required BuildContext context,
  required Palette p,
  required MoneyStrings t,
  required bool ar,
  required String current,
}) {
  return showModalBottomSheet<String>(
    useSafeArea: true,
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext ctx) => StatefulBuilder(
      builder: (BuildContext ctx, void Function(void Function()) setSheet) {
        final String query = _query;
        final List<String> results = _search(query);
        return Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.82,
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                14,
                Space.page,
                12,
              ),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(Radii.panel),
                ),
                border: Border.all(color: p.ring),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.pickIcon,
                    style: MoneyText.base(
                      p,
                      size: 15,
                      w: FontWeight.w700,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 10),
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
                        Icon(Icons.search_rounded, size: 17, color: p.ink3),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            onChanged: (String v) => setSheet(() => _query = v),
                            style: MoneyText.base(
                              p,
                              size: 13,
                              w: FontWeight.w500,
                              height: 1.2,
                              tracking: 0,
                            ),
                            decoration: InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: t.iconSearchHint,
                              hintStyle: MoneyText.base(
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
                    ),
                  ),
                  const SizedBox(height: 12),
                  // What he has chosen, at the size a category row draws it and
                  // a little larger, so the choice is judged at real size.
                  Row(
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
                          categoryIcon(current),
                          size: 18,
                          color: p.accentText,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: p.ring),
                        ),
                        child: Icon(
                          categoryIcon(current),
                          size: 26,
                          color: p.ink2,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t.iconPreviewLabel,
                          style: MoneyText.base(
                            p,
                            size: 11,
                            color: p.ink3,
                            height: 1.3,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: results.isEmpty
                        ? Center(
                            child: Text(
                              t.iconNoMatch,
                              textAlign: TextAlign.center,
                              style: MoneyText.base(
                                p,
                                size: 12.5,
                                color: p.ink2,
                                height: 1.4,
                                tracking: 0,
                              ),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.only(bottom: 8),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 4,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  childAspectRatio: 0.92,
                                ),
                            itemCount: results.length,
                            itemBuilder: (BuildContext c, int i) {
                              final String id = results[i];
                              final bool on = id == current;
                              return GestureDetector(
                                onTap: () => Navigator.of(ctx).pop(id),
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: on ? p.accentWash : p.surface2,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: on ? kAccent : p.ring,
                                      width: on ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Icon(
                                        categoryIcon(id),
                                        size: 20,
                                        color: on ? p.accentText : p.ink2,
                                      ),
                                      const SizedBox(height: 3),
                                      // The name is what he searches by, so it
                                      // is written where he looks.
                                      Text(
                                        iconLabel(id, ar: ar),
                                        maxLines: 2,
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        style: MoneyText.base(
                                          p,
                                          size: 8.5,
                                          w: FontWeight.w500,
                                          color: on ? p.accentText : p.ink3,
                                          height: 1.15,
                                          tracking: 0,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// The query lives at the top level of the sheet's builder so a rebuild from
/// the parent keeps it.
String _query = '';

/// The app's own marks first (they read best at row size), then every Material
/// glyph whose name contains what he typed. Arabic words are mapped to the
/// English names the font uses.
List<String> _search(String raw) {
  final String q = raw.trim().toLowerCase();
  if (q.isEmpty) {
    return <String>[
      ...kCategoryIcons,
      for (final String name in kMaterialIcons.keys) 'md:$name',
    ];
  }
  final List<String> words = <String>[q];
  for (final MapEntry<String, List<String>> e in _arabicAliases.entries) {
    if (e.key.contains(q) || q.contains(e.key)) words.addAll(e.value);
  }
  final Set<String> seen = <String>{};
  final List<String> out = <String>[];
  bool hit(String id) => words.any(
    (String w) =>
        id.contains(w) ||
        iconLabel(id, ar: false).contains(w) ||
        iconLabel(id, ar: true).contains(w),
  );
  for (final String id in kCategoryIcons) {
    if (hit(id)) {
      if (seen.add(id)) out.add(id);
    }
  }
  for (final String name in kMaterialIcons.keys) {
    final String id = 'md:$name';
    if (hit(id)) {
      if (seen.add(id)) out.add(id);
    }
  }
  return out;
}
