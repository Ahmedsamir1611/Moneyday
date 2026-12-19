import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/attachments.dart';
import '../data/avatar_store.dart';

import '../data/store.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';
import '../review.dart';

/// The account, as a page.
///
/// The header says who this is: the initials, the name, the address it is
/// signed in with. Under it, one row per field. A row shows what is recorded
/// and edits only itself, in its own sheet, so opening the page never asks for
/// anything and no field can be lost behind a page-wide form. The address is
/// shown, never edited: it is the account's, not the phone's.
///
/// Saving writes the device's own profile record, so it survives leaving the
/// page, a refresh from the account and a relaunch.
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
        child: ProfilePage(store: store),
      ),
    ),
  );
}

/// The header block: initials, name, address. Shared by this page and the top
/// of Settings, so the block he taps is the block he lands on.
class ProfileHeaderBlock extends StatelessWidget {
  const ProfileHeaderBlock({
    super.key,
    required this.store,
    required this.onTap,
    this.compact = false,
    this.onPickPhoto,
    this.onRemovePhoto,
  });

  final MoneyStore store;
  final VoidCallback? onTap;
  final bool compact;

  /// When set, the circle carries a camera badge. Only the Profile page passes
  /// it: the block on Settings is a door, not an editor.
  final VoidCallback? onPickPhoto;

  /// When set and there is a picture, the block offers to go back to initials.
  final VoidCallback? onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    // The review hook seeds a name for a capture; the store's own name wins
    // whenever there is one.
    final String name = store.data.settings.name.trim().isEmpty
        ? reviewProfileName.trim()
        : store.data.settings.name.trim();
    final String initials = name.isEmpty
        ? '?'
        : name
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String w) => w.characters.first)
              .join();
    final String address = store.signedIn || store.accountNeedsReauth
        ? store.accountEmail
        : t.accountNone;

    final Widget block = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: compact ? 72 : 84,
              height: compact ? 72 : 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: kAccent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: store.avatarKey.isEmpty
                  ? Text(
                      initials,
                      style: MoneyText.base(
                        p,
                        size: compact ? 24 : 28,
                        w: FontWeight.w700,
                        color: p.accentText,
                        height: 1,
                        tracking: 0,
                      ),
                    )
                  : FutureBuilder<Uint8List?>(
                      future: readPicture(store.avatarKey),
                      builder:
                          (BuildContext c, AsyncSnapshot<Uint8List?> snap) {
                            final Uint8List? bytes = snap.data;
                            if (bytes == null) {
                              // Nothing under the key: initials, not an empty
                              // circle.
                              return Text(
                                initials,
                                style: MoneyText.base(
                                  p,
                                  size: compact ? 24 : 28,
                                  w: FontWeight.w700,
                                  color: p.accentText,
                                  height: 1,
                                  tracking: 0,
                                ),
                              );
                            }
                            return ClipOval(
                              child: Image.memory(
                                bytes,
                                width: compact ? 72 : 84,
                                height: compact ? 72 : 84,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                              ),
                            );
                          },
                    ),
            ),
            if (onPickPhoto != null)
              Positioned(
                bottom: -2,
                right: -2,
                child: Semantics(
                  button: true,
                  label: t.profileAddPhoto,
                  child: GestureDetector(
                    onTap: onPickPhoto,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kAccent,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.surface, width: 2),
                      ),
                      child: const Icon(
                        Icons.photo_camera_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          name.isEmpty ? t.profileAddName : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MoneyText.base(
            p,
            size: 17,
            w: FontWeight.w700,
            color: name.isEmpty ? p.ink3 : null,
            height: 1.2,
            tracking: -0.01,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Flexible(
              child: Text(
                address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: MoneyText.base(
                  p,
                  size: 12.5,
                  color: p.ink3,
                  height: 1.2,
                  tracking: 0,
                ),
              ),
            ),
            if (store.accountVerified) ...<Widget>[
              const SizedBox(width: 5),
              Icon(Icons.verified_rounded, size: 15, color: p.accentText),
            ],
          ],
        ),
      ],
    );

    if (onTap == null) return block;
    return Semantics(
      container: true,
      button: true,
      label: '${name.isEmpty ? t.profileAddName : name}, $address',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: block,
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.store});

  final MoneyStore store;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  MoneyStrings get _t => MoneyStrings(widget.store.uiLang);

  @override
  void initState() {
    super.initState();
    // The page reads the store, so it redraws when the store changes: a field
    // saved in a sheet lands on its row without leaving the page.
    widget.store.addListener(_onStore);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  Future<void> _editField({bool phone = false, bool english = false}) async {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final bool ar = t.ar;
    // The sheet opens on what the row shows, not on a different source: the
    // review seed is the only case where the two could drift, and a field that
    // opens empty over a row that has a value is the defect this page exists
    // to end.
    final String current = phone
        ? widget.store.data.settings.phone
        : (english
              ? widget.store.data.settings.nameEn
              : (widget.store.data.settings.name.trim().isEmpty
                    ? reviewProfileName.trim()
                    : widget.store.data.settings.name));
    final TextEditingController c = TextEditingController(text: current);
    final String label = phone
        ? t.profilePhoneLabel
        : (english ? t.profileNameEnLabel : t.profileNameLabel);
    await showModalBottomSheet<void>(
      useSafeArea: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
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
                  label,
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
                  child: Center(
                    child: TextField(
                      controller: c,
                      autofocus: true,
                      keyboardType: phone
                          ? TextInputType.phone
                          : TextInputType.text,
                      textDirection: phone ? TextDirection.ltr : null,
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
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () async {
                    final String value = c.text.trim();
                    await widget.store.setProfile(
                      name: phone || english
                          ? widget.store.data.settings.name
                          : value,
                      nameEn: english
                          ? value
                          : widget.store.data.settings.nameEn,
                      phone: phone ? value : widget.store.data.settings.phone,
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
    // The sheet is still on screen while it animates out, and its field still
    // holds the controller. Disposing it the moment the route completes left a
    // field pointing at a dead controller, so it waits for the exit to finish.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    c.dispose();
  }

  /// The picture goes to the app's attachment store and the record keeps only
  /// its key, so nothing binary ever reaches the ledger document.
  Future<void> _pickPhoto() async {
    final MoneyStrings t = _t;
    final PickedPicture got = await pickPicture();
    if (!mounted) return;
    if (got.cancelled) return;
    if (!got.ok) {
      widget.store.showToast(got.error);
      return;
    }
    final String old = widget.store.avatarKey;
    // The bytes go to the account first: a picture that only ever lived on this
    // phone is a picture he loses with the app. A refusal is said out loud and
    // the phone keeps its own copy, so the next save sends it again.
    String remote = '';
    String refused = '';
    final Uint8List? bytes = await readPicture(got.key);
    if (bytes != null && bytes.isNotEmpty) {
      try {
        remote = await uploadAvatar(bytes);
      } catch (e) {
        refused = avatarRefusal(e);
      }
    }
    await widget.store.setAvatar(got.key, remote: remote);
    // The account holds it now, so the phone keeps no file: the bytes are in
    // memory for the screens that draw it, and that is all.
    if (remote.isNotEmpty) await deletePicture(got.key);
    if (old.isNotEmpty && old != got.key) await deletePicture(old);
    if (!mounted) return;
    widget.store.showToast(
      remote.isEmpty
          ? (refused.isEmpty ? t.profilePhotoSaved : refused)
          : t.profilePhotoSaved,
    );
  }

  Future<void> _removePhoto() async {
    final String old = widget.store.avatarKey;
    final String remote = widget.store.data.settings.avatar;
    await widget.store.setAvatar('');
    if (old.isNotEmpty) await deletePicture(old);
    if (remote.isNotEmpty) await deleteAvatar(remote);
    if (!mounted) return;
    widget.store.showToast(_t.profilePhotoRemoved);
  }

  Future<void> _changePassword() async {
    final String? bad = await widget.store.requestPasswordReset();
    if (!mounted) return;
    widget.store.showToast(bad ?? _t.resetSent);
  }

  @override
  Widget build(BuildContext context) {
    final MoneyScope scope = MoneyScope.of(context);
    final Palette p = scope.palette;
    final MoneyStrings t = scope.strings;
    final MoneyStore store = widget.store;
    // The review hook seeds a name for a capture; the store's own name wins
    // whenever there is one. The header and the Name row read the same value,
    // so a screen never says two things about one field.
    final String name = store.data.settings.name.trim().isEmpty
        ? reviewProfileName.trim()
        : store.data.settings.name.trim();
    final String phone = store.data.settings.phone.trim();
    final String nameEn = store.data.settings.nameEn.trim();
    final String address = store.signedIn || store.accountNeedsReauth
        ? store.accountEmail
        : t.accountNone;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CanvasBackground(
        spec: p.canvasSpec,
        child: SafeArea(
          bottom: false,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(
              bottom: Space.cardGap + bottomInset(context),
            ),
            children: <Widget>[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Row(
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
                    Expanded(
                      child: Text(
                        t.profileTitle,
                        style: MoneyText.base(
                          p,
                          size: 16,
                          w: FontWeight.w700,
                          height: 1.2,
                          tracking: -0.01,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FadeIn(
                child: ProfileHeaderBlock(
                  store: store,
                  onTap: null,
                  onPickPhoto: canPickPicture ? _pickPhoto : null,
                  onRemovePhoto: store.avatarKey.isEmpty ? null : _removePhoto,
                ),
              ),
              if (canPickPicture)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: GestureDetector(
                      onTap: store.avatarKey.isEmpty
                          ? _pickPhoto
                          : _removePhoto,
                      behavior: HitTestBehavior.opaque,
                      child: Text(
                        store.avatarKey.isEmpty
                            ? t.profileAddPhoto
                            : t.profileRemovePhoto,
                        style: MoneyText.link(p),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(Radii.panel),
                    border: Border.all(color: p.ring),
                  ),
                  child: Column(
                    children: <Widget>[
                      _row(
                        p,
                        t,
                        icon: Icons.person_outline_rounded,
                        label: t.profileNameLabel,
                        value: name.isEmpty ? t.profileAddName : name,
                        inviting: name.isEmpty,
                        onTap: () => _editField(phone: false),
                      ),
                      // The second name is offered, not asked: it appears as
                      // a field only when he has a different one, and
                      // otherwise as one quiet line he can open.
                      if (nameEn.isNotEmpty && nameEn != name)
                        _row(
                          p,
                          t,
                          icon: Icons.translate_rounded,
                          label: t.profileNameEnLabel,
                          value: nameEn,
                          ltr: true,
                          onTap: () => _editField(english: true),
                        )
                      else
                        _row(
                          p,
                          t,
                          icon: Icons.translate_rounded,
                          label: t.profileNameOther,
                          value: '',
                          onTap: () => _editField(english: true),
                        ),
                      _row(
                        p,
                        t,
                        icon: Icons.phone_outlined,
                        label: t.profilePhoneLabel,
                        value: phone.isEmpty ? t.profileAddPhone : phone,
                        inviting: phone.isEmpty,
                        ltr: phone.isNotEmpty,
                        onTap: () => _editField(phone: true),
                      ),
                      _row(
                        p,
                        t,
                        icon: Icons.alternate_email_rounded,
                        label: t.emailLabel,
                        value: address,
                        ltr: true,
                        badge: store.accountVerified,
                      ),
                      if (store.signedIn)
                        _row(
                          p,
                          t,
                          icon: Icons.lock_outline_rounded,
                          label: t.changePassword,
                          onTap: _changePassword,
                          last: true,
                        )
                      else
                        const SizedBox.shrink(),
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

  Widget _row(
    Palette p,
    MoneyStrings t, {
    required IconData icon,
    required String label,
    String? value,
    bool inviting = false,
    bool ltr = false,
    bool badge = false,
    bool last = false,
    VoidCallback? onTap,
  }) {
    final Widget body = Container(
      constraints: const BoxConstraints(minHeight: Space.rowTall),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: Space.s3),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.ring)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: p.ink2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: MoneyText.base(
                    p,
                    size: 11,
                    w: FontWeight.w600,
                    color: p.ink3,
                    height: 1.2,
                    tracking: 0,
                  ),
                ),
                if (value != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: ltr ? TextDirection.ltr : null,
                          style: MoneyText.base(
                            p,
                            size: 13.5,
                            w: FontWeight.w600,
                            color: inviting ? p.ink3 : null,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                      if (badge) ...<Widget>[
                        const SizedBox(width: 5),
                        Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: p.accentText,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null)
            // The chevron points the way the screen reads. Pinned to LTR so
            // the glyph itself is not mirrored a second time by the page's
            // direction: in Arabic the row's forward arrow points left.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Icon(
                t.ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                size: 18,
                color: p.ink3,
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return body;
    return Semantics(
      container: true,
      button: true,
      label: value == null ? label : '$label, $value',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: body,
      ),
    );
  }
}
