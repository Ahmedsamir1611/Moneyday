/// Analytics: what the web hosts actually saw.
///
/// Every figure comes from one call to the database function admin_web_stats,
/// which does its counting on the server in Cairo time. The screen draws what
/// the server returned and nothing it made up: words when there is nothing yet,
/// the database's own sentence when the read was refused, and never a zero
/// standing in for either of those.
library;

import 'package:flutter/material.dart';

import 'data.dart';
import 'design/tokens.dart';
import 'shell.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.p,
    required this.t,
    this.read,
    this.header,
  });

  final Palette p;
  final T t;

  /// The numbers, handed in by the shell so a capture can draw the same screen
  /// from the real function.
  final Future<WebStats> Function(int days)? read;
  final Widget? header;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int _days = 1;
  bool _loading = false;
  WebStats? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.read != null) _load(_days);
  }

  Future<void> _load(int days) async {
    final Future<WebStats> Function(int days)? read = widget.read;
    if (read == null) return;
    setState(() {
      _days = days;
      _loading = true;
      _error = null;
    });
    final WebStats stats = await read(days);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _stats = stats;
      _error = (stats.error == null || stats.error!.isEmpty) ? null : stats.error;
    });
  }

  String _n(int v) => localizeDigits('$v', ar: widget.t.ar);

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final T t = widget.t;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Space.s5, Space.s4, Space.s5, Space.s6),
      children: <Widget>[
        if (widget.header != null) widget.header!,
        const SizedBox(height: Space.s4),
        Row(
          textDirection: t.dir,
          children: <Widget>[
            _chip(p, t, 1, t.today),
            const SizedBox(width: Space.s2),
            _chip(p, t, 7, t.days7),
            const SizedBox(width: Space.s2),
            _chip(p, t, 30, t.days30),
            const Spacer(),
            if (_loading)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.accentText),
              ),
          ],
        ),
        const SizedBox(height: Space.s4),
        if (_error != null)
          _card(
            p,
            child: Text(
              _error!,
              textDirection: t.dir,
              style: TextStyle(color: p.neg, fontSize: 13, height: 1.5),
            ),
          )
        else if (_stats != null && !_stats!.hasAny)
          _card(
            p,
            child: Text(
              t.noVisits,
              textDirection: t.dir,
              style: TextStyle(color: p.ink2, fontSize: 13, height: 1.5),
            ),
          )
        else if (_stats != null) ...<Widget>[
          _card(
            p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  textDirection: t.dir,
                  children: <Widget>[
                    _figure(p, t, t.loads, _stats!.loads),
                    _figure(p, t, t.visitors, _stats!.visitors),
                    _figure(p, t, t.trials, _stats!.trials),
                    _figure(p, t, t.apks, _stats!.apks),
                  ],
                ),
                const SizedBox(height: Space.s3),
                Text(
                  '${t.lastHit} ${_clock(_stats!.lastHit, t)}',
                  textDirection: t.dir,
                  style: TextStyle(color: p.ink3, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s4),
          _section(p, t, t.byHost),
          _card(
            p,
            child: Column(
              children: <Widget>[
                for (final HostStats h in _stats!.byHost)
                  _line(
                    p,
                    t,
                    h.host,
                    '${_n(h.loads)} ${t.loads.toLowerCase()} · '
                    '${_n(h.visitors)} ${t.visitors.toLowerCase()} · '
                    '${_n(h.trials)} ${t.trials.toLowerCase()} · '
                    '${_n(h.apks)} ${t.apks.toLowerCase()}',
                  ),
                if (_stats!.byHost.isEmpty)
                  Text(
                    t.noVisits,
                    style: TextStyle(color: p.ink2, fontSize: 12.5),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.s4),
          _section(p, t, t.hourByHour),
          _card(
            p,
            child: Column(
              children: <Widget>[
                for (final HourStats h in _stats!.hourly)
                  _line(
                    p,
                    t,
                    '${_n(h.hour)}:00',
                    '${_n(h.loads)} · ${_n(h.visitors)}',
                  ),
                if (_stats!.hourly.isEmpty)
                  Text(t.noVisits, style: TextStyle(color: p.ink2, fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(height: Space.s4),
          _section(p, t, t.dayByDay),
          _card(
            p,
            child: Column(
              children: <Widget>[
                for (final DayStats d in _stats!.daily)
                  _line(
                    p,
                    t,
                    d.day,
                    '${_n(d.loads)} · ${_n(d.visitors)} · '
                    '${_n(d.trials)} · ${_n(d.apks)}',
                  ),
                if (_stats!.daily.isEmpty)
                  Text(t.noVisits, style: TextStyle(color: p.ink2, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _clock(DateTime? at, T t) {
    if (at == null) return '—';
    final DateTime local = at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return localizeDigits(
      '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}',
      ar: t.ar,
    );
  }

  Widget _chip(Palette p, T t, int days, String label) {
    final bool on = _days == days;
    return GestureDetector(
      onTap: () => _load(days),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
        decoration: BoxDecoration(
          color: on ? p.accentText.withValues(alpha: 0.14) : p.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? p.accentText : p.rim),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: on ? p.accentText : p.ink2,
            fontSize: 12,
            fontWeight: on ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _figure(Palette p, T t, String label, int value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _n(value),
              style: TextStyle(color: p.ink, fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: p.ink3, fontSize: 11)),
          ],
        ),
      );

  Widget _section(Palette p, T t, String title) => Padding(
        padding: const EdgeInsets.only(bottom: Space.s2),
        child: Text(
          title,
          textDirection: t.dir,
          style: TextStyle(color: p.ink2, fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      );

  Widget _line(Palette p, T t, String left, String right) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          textDirection: t.dir,
          children: <Widget>[
            Expanded(
              child: Text(
                left,
                style: TextStyle(color: p.ink, fontSize: 12.5),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(right, style: TextStyle(color: p.ink2, fontSize: 12)),
          ],
        ),
      );

  Widget _card(Palette p, {required Widget child}) => Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.rim),
        ),
        child: child,
      );
}
