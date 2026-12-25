/// Users: who has an account, and the two switches the phone is allowed to
/// flip. It never shows anyone's entries or balances - the server refuses
/// those reads, and the screen does not pretend otherwise.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'data.dart';
import 'design/tokens.dart';
import 'shell.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({
    super.key,
    required this.p,
    required this.t,
    this.read,
    this.write,
    this.remove,
    this.header,
    this.meId,
  });

  final Palette p;
  final T t;

  /// The read and the two writes, handed in by the shell so a capture can
  /// draw the same screen from the same rows without a network call.
  final Future<UserPage> Function({int offset, int limit, String query})? read;
  final Future<String?> Function(String id, {bool? disabled, bool? admin})? write;

  /// Permanent delete, done by admin_delete_user() in the database.
  final Future<String?> Function(String id)? remove;

  /// The signed-in admin's own id. Their row shows a quiet marker instead of
  /// the two switches: nobody disables or demotes themselves from here.
  final String? meId;
  final Widget? header;

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final TextEditingController _search = TextEditingController();
  final List<UserRow> _rows = <UserRow>[];
  Timer? _debounce;
  bool _loading = false;
  bool _more = false;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    if (widget.read != null) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    final Future<UserPage> Function({int offset, int limit, String query})? read = widget.read;
    if (read == null || _loading) return;
    setState(() {
      _loading = true;
      if (!append) _error = null;
    });
    final UserPage page = await read(
      offset: append ? _rows.length : 0,
      limit: 30,
      query: _search.text,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _more = page.hasMore;
      if (page.error != null) {
        _error = page.error;
      } else if (append) {
        _rows.addAll(page.rows);
      } else {
        _rows
          ..clear()
          ..addAll(page.rows);
      }
    });
  }

  void _searchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _load());
  }

  Future<void> _flip(UserRow row, {bool? disabled, bool? admin}) async {
    final Future<String?> Function(String id, {bool? disabled, bool? admin})? write = widget.write;
    if (write == null || _busyId != null) return;
    final T t = widget.t;
    final bool on = disabled ?? admin ?? false;
    final String title = disabled != null
        ? (on ? t.confirmDisable : t.confirmEnable)
        : (on ? t.confirmMakeAdmin : t.confirmRemoveAdmin);
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        backgroundColor: widget.p.sheet,
        title: Text(title, style: TextStyle(color: widget.p.ink, fontSize: 16)),
        content: Text(row.label, style: TextStyle(color: widget.p.ink2, fontSize: 13.5)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(t.cancel, style: TextStyle(color: widget.p.ink2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(t.confirm, style: TextStyle(color: kAccentTint, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (go != true) return;
    setState(() => _busyId = row.id);
    final String? err = await write(row.id, disabled: disabled, admin: admin);
    if (!mounted) return;
    setState(() {
      _busyId = null;
      _error = err;
    });
    // Read the row back from the server: the badge shows what the database
    // holds, not what the button hoped.
    if (err == null) await _load();
  }

  Future<void> _delete(UserRow row) async {
    final Future<String?> Function(String id)? remove = widget.remove;
    if (remove == null || _busyId != null) return;
    final T t = widget.t;
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        backgroundColor: widget.p.sheet,
        title: Text(t.confirmDelete, style: TextStyle(color: widget.p.ink, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(row.label, style: TextStyle(color: widget.p.ink, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(t.deleteBody, style: TextStyle(color: widget.p.ink2, fontSize: 13, height: 1.4)),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(t.cancel, style: TextStyle(color: widget.p.ink2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(t.delete, style: TextStyle(color: kAccentTint, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (go != true) return;
    setState(() => _busyId = row.id);
    final String? err = await remove(row.id);
    if (!mounted) return;
    setState(() {
      _busyId = null;
      _error = err;
    });
    // The row is gone on the server: read the page again rather than dropping
    // it from the list on faith.
    if (err == null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final T t = widget.t;
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        if (widget.header != null) widget.header!,
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: TextField(
            controller: _search,
            onChanged: _searchChanged,
            textDirection: t.dir,
            style: TextStyle(color: p.ink, fontSize: 14),
            decoration: InputDecoration(
              hintText: t.searchUsers,
              hintStyle: TextStyle(color: p.ink3, fontSize: 14),
              prefixIcon: Icon(Icons.search, size: 19, color: p.ink3),
              filled: true,
              fillColor: p.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Radii.tile),
                borderSide: BorderSide(color: p.ring),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Radii.tile),
                borderSide: BorderSide(color: p.ring),
              ),
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: Text(_error!, style: TextStyle(color: p.neg, fontSize: 12.5, height: 1.45)),
          ),
        if (widget.read == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: Text(t.notConnected, style: TextStyle(color: p.ink2, fontSize: 12.5, height: 1.5)),
          )
        else if (_loading && _rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: Text(t.reading, style: TextStyle(color: p.ink3, fontSize: 12.5)),
          )
        else if (_rows.isEmpty && !_loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: Text(t.noUsers, style: TextStyle(color: p.ink2, fontSize: 12.5)),
          ),
        for (final UserRow row in _rows)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: _UserCard(
              p: p,
              t: t,
              row: row,
              isMe: widget.meId != null && row.id == widget.meId,
              busy: _busyId == row.id,
              onDisable: () => _flip(row, disabled: !row.disabled),
              onAdmin: () => _flip(row, admin: !row.admin),
              onDelete: () => _delete(row),
            ),
          ),
        if (_more)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: TextButton(
              onPressed: () => _load(append: true),
              child: Text(t.loadMore, style: TextStyle(color: p.ink2, fontSize: 13.5)),
            ),
          ),
      ],
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.p,
    required this.t,
    required this.row,
    required this.busy,
    required this.onDisable,
    required this.onAdmin,
    required this.onDelete,
    this.isMe = false,
  });

  final Palette p;
  final T t;
  final UserRow row;
  final bool busy;
  final VoidCallback onDisable;
  final VoidCallback onAdmin;
  final VoidCallback onDelete;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(row.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 14.5,
                          fontWeight: row.name.isNotEmpty ? FontWeight.w600 : FontWeight.w500,
                        )),
                    if (row.name.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(row.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.ink3, fontSize: 12)),
                    ],
                  ],
                ),
              ),
              if (row.admin) _Badge(p: p, label: t.adminBadge, color: kAccentTint),
              if (row.disabled) ...<Widget>[
                const SizedBox(width: 6),
                _Badge(p: p, label: t.disabledBadge, color: p.neg),
              ],
            ],
          ),
          const SizedBox(height: Space.s2),
          Text(
            '${t.joined} ${formatDay(row.joined, t)}'
            '${row.lastSeen == null ? '' : ' · ${t.lastSeen} ${formatDay(row.lastSeen, t)}'}',
            textDirection: t.dir,
            style: TextStyle(color: p.ink3, fontSize: 11.5),
          ),
          const SizedBox(height: Space.s3),
          Row(
            textDirection: t.dir,
            children: <Widget>[
              if (isMe)
                Text(t.you,
                    style: TextStyle(color: p.ink3, fontSize: 12, fontWeight: FontWeight.w600))
              else ...<Widget>[
                _Chip(p: p, label: row.disabled ? t.enable : t.disable, onTap: busy ? null : onDisable),
                const SizedBox(width: Space.s2),
                _Chip(p: p, label: row.admin ? t.removeAdmin : t.makeAdmin, onTap: busy ? null : onAdmin),
                const SizedBox(width: Space.s2),
                _Chip(p: p, label: t.delete, onTap: busy ? null : onDelete, danger: true),
              ],
              const Spacer(),
              if (busy)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kAccentTint),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.p, required this.label, required this.color});
  final Palette p;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w600)),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.p, required this.label, required this.onTap, this.danger = false});
  final Palette p;
  final String label;
  final VoidCallback? onTap;

  /// A destructive action: the label is tinted so it does not read like the
  /// two switches beside it.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: p.surface2,
      borderRadius: BorderRadius.circular(Radii.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.chip),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(label,
              style: TextStyle(
                color: onTap == null ? p.ink3 : (danger ? kAccentTint : p.ink),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              )),
        ),
      ),
    );
  }
}

/// A date the way he reads one: the day, the month by name, the year, and
/// Arabic-Indic digits on the Arabic screen.
String formatDay(DateTime? d, T t) {
  if (d == null) return t.dash();
  const List<String> en = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  const List<String> ar = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  final String month = t.ar ? ar[d.month - 1] : en[d.month - 1];
  return localizeDigits('${d.day} $month ${d.year}', ar: t.ar);
}
