import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../design/motion.dart';

import '../data/models.dart';
import '../data/store.dart';

import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import 'verify_page.dart';

/// His own file: who this device belongs to, what it holds, and the one thing
/// that can be verified. There is no account here and nothing is synced.
Future<void> showProfilePage(
  BuildContext context, {
  required MoneyStore store,
}) {
  final MoneyScope scope = MoneyScope.of(context);
  return Navigator.of(context).push<void>(
    appPageRoute<void>(
      MoneyScope(
        palette: scope.palette,
        strings: scope.strings,
        rtl: scope.rtl,
        store: store,
        child: _ProfilePage(store: store),
      ),
    ),
  );
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage({required this.store});
  final MoneyStore store;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  /// What to say when the camera or the gallery would not open. Cleared as
  /// soon as a picture lands, so it never sits there stale.
  String _photoNote = '';

  /// The picture comes from the camera or the gallery, is shrunk before it is
  /// kept, and lives with the profile on this phone. Declining is not a dead
  /// end: his initial stays.
  Future<void> _pickPicture() async {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final int? which = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: kSheetStyle,
      builder: (BuildContext ctx) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset(ctx)),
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
                t.photoAdd,
                style: MoneyText.base(
                  p,
                  size: 15,
                  w: FontWeight.w700,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
              const SizedBox(height: 12),
              _pickRow(ctx, p, Icons.photo_camera_rounded, t.photoCamera, 0),
              const SizedBox(height: 8),
              _pickRow(ctx, p, Icons.photo_library_rounded, t.photoGallery, 1),
              if (widget.store.data.settings.avatar.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                _pickRow(
                  ctx,
                  p,
                  Icons.delete_outline_rounded,
                  t.photoRemove,
                  2,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (which == null) return;
    if (which == 2) {
      await widget.store.setAvatar('');
      if (mounted) setState(() => _photoNote = '');
      return;
    }
    try {
      final XFile? file = await ImagePicker().pickImage(
        source: which == 0 ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 82,
      );
      if (file == null) return; // he closed the picker himself
      final Uint8List bytes = await file.readAsBytes();
      await widget.store.setAvatar(base64Encode(bytes));
      if (mounted) setState(() => _photoNote = '');
    } on PlatformException {
      if (mounted) setState(() => _photoNote = t.photoDenied);
    } catch (_) {
      if (mounted) setState(() => _photoNote = t.photoDenied);
    }
  }

  Widget _pickRow(
    BuildContext ctx,
    Palette p,
    IconData icon,
    String label,
    int value,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(ctx).pop(value),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.ring),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: p.ink2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: MoneyText.base(
                  p,
                  size: 13.5,
                  w: FontWeight.w600,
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

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final Settings s = widget.store.data.settings;

    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CanvasBackground(
          spec: p.canvasSpec,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              Space.page,
              MediaQuery.of(context).padding.top + 10,
              Space.page,
              28 + bottomInset(context),
            ),
            children: <Widget>[
              Row(
                children: <Widget>[
                  GestureDetector(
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
                  const SizedBox(width: 10),
                  Text(
                    t.profileTitle,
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
              const SizedBox(height: 22),
              _identityCard(p, t, s),
              if (_photoNote.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _photoNote,
                  style: MoneyText.base(
                    p,
                    size: 11.5,
                    color: p.ink3,
                    height: 1.4,
                    tracking: 0,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _usageCard(p, t),
              const SizedBox(height: 16),
              Text(
                t.closingLine,
                style: MoneyText.base(
                  p,
                  size: 11.5,
                  color: p.ink3,
                  height: 1.45,
                  tracking: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// His name and phone, typed by him. Nothing is prefilled and nothing is
  /// invented: an empty field stays empty.
  Future<void> _editIdentity(Palette p, MoneyStrings t, Settings s) async {
    final TextEditingController name = TextEditingController(text: s.name);
    final TextEditingController phone = TextEditingController(text: s.phone);
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Directionality(
          textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              Space.page,
              18,
              Space.page,
              18 + bottomInset(ctx),
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t.profileEditTitle,
                  style: MoneyText.base(
                    p,
                    size: 15,
                    w: FontWeight.w700,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 12),
                _field(p, t, name, t.profileNameLabel),
                const SizedBox(height: 10),
                _field(p, t, phone, t.profilePhoneLabel, numeric: true),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () async {
                    await widget.store.setProfile(
                      name: name.text.trim(),
                      phone: phone.text.trim(),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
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
    );
    name.dispose();
    phone.dispose();
  }

  Widget _field(
    Palette p,
    MoneyStrings t,
    TextEditingController c,
    String label, {
    bool numeric = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: MoneyText.label(p)),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.ring),
          ),
          child: Center(
            child: TextField(
              controller: c,
              keyboardType: numeric ? TextInputType.phone : TextInputType.text,
              textDirection: numeric ? TextDirection.ltr : null,
              style: MoneyText.base(
                p,
                size: 14,
                w: FontWeight.w600,
                height: 1.2,
                tracking: 0,
              ),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _identityCard(Palette p, MoneyStrings t, Settings s) {
    final String initials = s.name.trim().isEmpty
        ? '?'
        : s.name
              .trim()
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String w) => w.characters.first)
              .join();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.hero),
        gradient: LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: <Color>[kAccent, kAccentSecond],
        ),
      ),
      child: Row(
        children: <Widget>[
          // His picture, and the way to set or change it. Without one the
          // circle carries his initial, which is a finished state, not a
          // placeholder waiting to be filled.
          Semantics(
            button: true,
            label: t.photoAdd,
            child: GestureDetector(
              onTap: _pickPicture,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ),
                child: s.avatar.isEmpty
                    ? Text(
                        initials,
                        style: MoneyText.base(
                          p,
                          size: 20,
                          w: FontWeight.w700,
                          color: Colors.white,
                          height: 1.1,
                          tracking: 0,
                        ),
                      )
                    : ClipOval(
                        child: Image.memory(
                          base64Decode(s.avatar),
                          width: 62,
                          height: 62,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // A new account has no name and no phone: the card asks for
                // them instead of showing something he did not enter.
                GestureDetector(
                  onTap: () => _editIdentity(p, t, s),
                  behavior: HitTestBehavior.opaque,
                  child: Text(
                    s.name.trim().isEmpty ? t.profileAddName : s.name,
                    style: MoneyText.base(
                      p,
                      size: 17,
                      w: FontWeight.w700,
                      color: s.name.trim().isEmpty
                          ? Colors.white.withValues(alpha: 0.78)
                          : Colors.white,
                      height: 1.2,
                      tracking: -0.01,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                GestureDetector(
                  onTap: () => _editIdentity(p, t, s),
                  behavior: HitTestBehavior.opaque,
                  child: Text(
                    s.phone.trim().isEmpty ? t.profileAddPhone : s.phone,
                    textDirection: s.phone.trim().isEmpty
                        ? (t.ar ? TextDirection.rtl : TextDirection.ltr)
                        : TextDirection.ltr,
                    style: MoneyText.base(
                      p,
                      size: 12.5,
                      w: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.82),
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  // An unverified badge is the way back to the step that earns
                  // it, so nobody is stuck unverified with no route.
                  onTap: s.emailVerified
                      ? null
                      : () => showVerifyPage(context, store: widget.store),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(9, 4, 10, 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: s.emailVerified ? 0.24 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: s.emailVerified ? 0.0 : 0.35,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          s.emailVerified
                              ? Icons.verified_rounded
                              : Icons.shield_outlined,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          s.emailVerified
                              ? t.verifiedLabel
                              : t.notVerifiedLabel,
                          style: MoneyText.base(
                            p,
                            size: 11,
                            w: FontWeight.w700,
                            color: Colors.white,
                            height: 1.1,
                            tracking: 0,
                          ),
                        ),
                        if (!s.emailVerified) ...<Widget>[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// How he uses the app, not what he spends: the rhythm of days he recorded on.
  /// One figure carries the weight, a strip shows the shape of the month, and
  /// the rest sits small around it.
  Widget _usageCard(Palette p, MoneyStrings t) {
    final List<Entry> entries = widget.store.data.entries;
    final Set<String> days = <String>{for (final Entry e in entries) e.date};
    final List<String> sorted = days.toList()..sort();

    int longest = 0;
    int run = 0;
    DateTime? previous;
    for (final String d in sorted) {
      final DateTime day = DateTime.tryParse(d) ?? DateTime(2000);
      run = (previous != null && day.difference(previous).inDays == 1)
          ? run + 1
          : 1;
      if (run > longest) longest = run;
      previous = day;
    }

    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    String ago = '-';
    if (sorted.isNotEmpty) {
      final DateTime last = DateTime.tryParse(sorted.last) ?? today;
      final int gap = today.difference(last).inDays;
      ago = gap == 0
          ? t.todayLabel
          : (gap == 1 ? (t.ar ? 'امبارح' : 'yesterday') : t.daysCount(gap));
    }

    String key(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final List<bool> strip = <bool>[
      for (int i = 29; i >= 0; i--)
        days.contains(key(today.subtract(Duration(days: i)))),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.panel),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(t.usageLabel.toUpperCase(), style: MoneyText.label(p)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${days.length}',
                textDirection: TextDirection.ltr,
                style: MoneyText.base(
                  p,
                  size: 44,
                  w: FontWeight.w700,
                  height: 1,
                  tracking: -0.03,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  t.daysRecorded,
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink2,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 34,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (int i = 0; i < strip.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: Container(
                        height: strip[i]
                            ? (i == strip.length - 1 ? 34 : 26)
                            : 8,
                        decoration: BoxDecoration(
                          color: strip[i]
                              ? (i == strip.length - 1
                                    ? kAccent
                                    : kAccent.withValues(alpha: 0.55))
                              : p.surface2,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: strip[i] ? Colors.transparent : p.ring,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(child: _miniFact(p, t.longestRun, t.daysCount(longest))),
              Expanded(child: _miniFact(p, t.lastEntry, ago)),
            ],
          ),
          const SizedBox(height: 10),
          _miniFact(p, t.firstEntry, sorted.isEmpty ? '-' : sorted.first),
        ],
      ),
    );
  }

  Widget _miniFact(Palette p, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label.toUpperCase(), style: MoneyText.label(p)),
        const SizedBox(height: 3),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: MoneyText.base(
            p,
            size: 13,
            w: FontWeight.w700,
            height: 1.2,
            tracking: 0,
          ),
        ),
      ],
    );
  }
}
