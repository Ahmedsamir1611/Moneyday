/// Activity: what the admins did, newest first, plus recent signups. Read-only.
library;

import 'package:flutter/material.dart';

import 'design/tokens.dart';
import 'shell.dart';
import 'users_screen.dart' show formatDay;

class ActionRow {
  const ActionRow({required this.action, required this.when, required this.actor});
  final String action;
  final DateTime? when;
  final String actor;

  static ActionRow from(Map<String, dynamic> m) => ActionRow(
        action: (m['action'] as String?) ?? '',
        when: DateTime.tryParse((m['created_at'] as String?) ?? '')?.toLocal(),
        actor: (m['actor'] as String?) ?? '',
      );
}

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.p, required this.t, this.read, this.header});
  final Palette p;
  final T t;
  final Future<(List<ActionRow>, String?)> Function()? read;
  final Widget? header;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  List<ActionRow> _rows = <ActionRow>[];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.read != null) _load();
  }

  Future<void> _load() async {
    final Future<(List<ActionRow>, String?)> Function()? read = widget.read;
    if (read == null || _loading) return;
    setState(() => _loading = true);
    final (List<ActionRow> rows, String? err) = await read();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _rows = rows;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final T t = widget.t;
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        if (widget.header != null) widget.header!,
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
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
        else if (_rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: Text(t.nothingYet, style: TextStyle(color: p.ink2, fontSize: 13)),
          ),
        for (final ActionRow r in _rows)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: Container(
              padding: const EdgeInsets.all(Space.s4),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(Radii.card),
                border: Border.all(color: p.ring),
              ),
              child: Row(
                textDirection: t.dir,
                children: <Widget>[
                  Expanded(
                    child: Text(actionLabel(r.action, t),
                        style: TextStyle(color: p.ink, fontSize: 13.5, fontWeight: FontWeight.w600)),
                  ),
                  Text(formatDay(r.when, t), style: TextStyle(color: p.ink3, fontSize: 11.5)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String actionLabel(String action, T t) {
  switch (action) {
    case 'claim_admin':
      return t.actClaim;
    case 'disable_user':
      return t.actDisable;
    case 'enable_user':
      return t.actEnable;
    case 'make_admin':
      return t.actMakeAdmin;
    case 'remove_admin':
      return t.actRemoveAdmin;
    case 'publish_release':
      return t.actPublish;
    case 'save_config':
      return t.actSaveConfig;
    default:
      return action;
  }
}
