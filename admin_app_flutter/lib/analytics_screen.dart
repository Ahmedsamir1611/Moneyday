/// Analytics: what the web hosts actually saw.
///
/// Every figure comes from one call to the database function admin_web_stats,
/// which does its counting on the server in Cairo time. The screen draws what
/// the server returned and nothing it made up: words when there is nothing yet,
/// the database's own sentence when the read was refused, and never a zero
/// standing in for either of those.
///
/// The shape is the panel's own: one accent hero for the two numbers that
/// matter, the two hosts compared with a bar each, and the day and the window
/// drawn as bars so a post's effect has a silhouette instead of a list.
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
    this.startDays = 1,
  });

  final Palette p;
  final T t;

  /// The numbers, handed in by the shell so a capture can draw the same screen
  /// from the real function.
  final Future<WebStats> Function(int days)? read;
  final Widget? header;

  /// Which range opens first. The panel opens on today; a capture can open on
  /// a longer window to show the trend.
  final int startDays;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late int _days = widget.startDays;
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

  /// One, or many. A row that says "1 visitors" reads like a machine wrote it.
  String _count(int n, String one, String many) =>
      '${_n(n)} ${n == 1 ? one : many}';

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final T t = widget.t;
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s6),
      children: <Widget>[
        if (widget.header != null) widget.header!,
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _range(p, t),
              const SizedBox(height: Space.s3),
              if (_error != null)
                _note(p, t, _error!, bad: true)
              else if (_stats != null && !_stats!.hasAny)
                _note(p, t, t.noVisits)
              else if (_stats != null) ...<Widget>[
                _hero(p, t, _stats!),
                const SizedBox(height: Space.s4),
                _sectionTitle(p, t, t.byHost),
                _hosts(p, t, _stats!),
                const SizedBox(height: Space.s4),
                _sectionTitle(p, t, t.hourByHour),
                _hourChart(p, t, _stats!),
                // Today's shape is the hour chart above; a single bar under it
                // would be a bar chart of one day, which says nothing.
                if (_stats!.days > 1) ...<Widget>[
                  const SizedBox(height: Space.s4),
                  _sectionTitle(p, t, t.dayByDay),
                  _dayChart(p, t, _stats!),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------- the range --

  Widget _range(Palette p, T t) {
    Widget chip(int days, String label) {
      final bool on = _days == days;
      return GestureDetector(
        onTap: () => _load(days),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: 7),
          decoration: BoxDecoration(
            color: on ? p.accentText : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? (p.bright ? Colors.white : p.canvas) : p.ink2,
              fontSize: 12,
              fontWeight: on ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return Row(
      textDirection: t.dir,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: p.surface2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.rim),
          ),
          child: Row(
            children: <Widget>[
              chip(1, t.today),
              chip(7, t.days7),
              chip(30, t.days30),
            ],
          ),
        ),
        const Spacer(),
        if (_loading)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: p.accentText),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------- hero --

  Widget _hero(Palette p, T t, WebStats s) {
    final String window = _days == 1 ? t.today : (_days == 7 ? t.days7 : t.days30);
    return Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        gradient: p.heroGradient,
        borderRadius: BorderRadius.circular(Radii.hero),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            window.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 10.5,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: Space.s2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                _n(s.loads),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 46,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(width: Space.s2),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  t.loads.toLowerCase(),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12.5),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      _n(s.visitors),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      t.visitors.toLowerCase(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s4),
          Row(
            children: <Widget>[
              _heroSide(t.trials, s.trials, t),
              const SizedBox(width: Space.s5),
              _heroSide(t.apks, s.apks, t),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroSide(String label, int value, T t) => Row(
        children: <Widget>[
          Text(
            _n(value),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label.toLowerCase(),
            style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 11.5),
          ),
        ],
      );

  // ------------------------------------------------------------------ hosts --

  Widget _hosts(Palette p, T t, WebStats s) {
    final int most = s.byHost.isEmpty
        ? 0
        : s.byHost.map((HostStats h) => h.loads).reduce((int a, int b) => a > b ? a : b);
    return _card(
      p,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < s.byHost.length; i++) ...<Widget>[
            if (i > 0) Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s3),
              child: Divider(height: 1, color: p.rim),
            ),
            _hostRow(p, t, s.byHost[i], most),
          ],
          if (s.byHost.isEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(t.noVisits, style: TextStyle(color: p.ink2, fontSize: 12.5)),
            ),
        ],
      ),
    );
  }

  Widget _hostRow(Palette p, T t, HostStats h, int most) {
    final double share = most == 0 ? 0 : (h.loads / most).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          textDirection: t.dir,
          children: <Widget>[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: p.accentText, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                h.host,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(color: p.ink, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              _count(h.loads, t.openOne, t.loads.toLowerCase()),
              style: TextStyle(color: p.ink2, fontSize: 11.5),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 7,
            color: p.track,
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: share,
              child: Container(
                decoration: BoxDecoration(
                  color: p.accentText,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          '${_count(h.visitors, t.visitorOne, t.visitors.toLowerCase())}'
          ' · ${_count(h.trials, t.trialOne, t.trials.toLowerCase())}'
          ' · ${_count(h.apks, t.downloadOne, t.apks.toLowerCase())}',
          textDirection: t.dir,
          style: TextStyle(color: p.ink2, fontSize: 11.5),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ charts --

  Widget _hourChart(Palette p, T t, WebStats s) {
    final Map<int, HourStats> byHour = <int, HourStats>{
      for (final HourStats h in s.hourly) h.hour: h,
    };
    final List<int> loads = <int>[for (int i = 0; i < 24; i++) byHour[i]?.loads ?? 0];
    final int most = loads.isEmpty ? 0 : loads.reduce((int a, int b) => a > b ? a : b);
    final int peak = most == 0 ? -1 : loads.indexOf(most);
    return _card(
      p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                peak < 0 ? '—' : '${t.peak} ${_n(peak)}:00',
                style: TextStyle(color: p.ink2, fontSize: 11.5),
              ),
              const Spacer(),
              Text(
                t.today,
                style: TextStyle(color: p.ink3, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: Space.s3),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (int i = 0; i < 24; i++) ...<Widget>[
                  if (i == 0 || i == 6 || i == 12 || i == 18) const SizedBox(width: 3),
                  Expanded(
                    child: _bar(
                      p,
                      value: loads[i],
                      most: most,
                      highlight: i == peak,
                    ),
                  ),
                  const SizedBox(width: 2),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              for (final String label in <String>['00', '06', '12', '18', '23'])
                Expanded(
                  child: Text(
                    localizeDigits(label, ar: t.ar),
                    textAlign: label == '00'
                        ? TextAlign.start
                        : (label == '23' ? TextAlign.end : TextAlign.center),
                    style: TextStyle(color: p.ink3, fontSize: 9.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dayChart(Palette p, T t, WebStats s) {
    final List<DayStats> days = s.daily;
    final int most = days.isEmpty
        ? 0
        : days.map((DayStats d) => d.loads).reduce((int a, int b) => a > b ? a : b);
    final String first = days.isEmpty ? '' : _short(days.first.day);
    final String last = days.isEmpty ? '' : _short(days.last.day);
    return _card(
      p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                most == 0 ? '—' : '${t.best} ${_n(most)}',
                style: TextStyle(color: p.ink2, fontSize: 11.5),
              ),
              const Spacer(),
              Text(
                _days == 7 ? t.days7 : t.days30,
                style: TextStyle(color: p.ink3, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: Space.s3),
          SizedBox(
            height: 84,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (final DayStats d in days) ...<Widget>[
                  Expanded(
                    child: _bar(p, value: d.loads, most: most, highlight: d.loads == most && most > 0),
                  ),
                  if (days.length <= 10) const SizedBox(width: 6) else const SizedBox(width: 2),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Text(first, style: TextStyle(color: p.ink3, fontSize: 9.5)),
              const Spacer(),
              Text(last, style: TextStyle(color: p.ink3, fontSize: 9.5)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar(Palette p, {required int value, required int most, required bool highlight}) {
    final double h = most == 0 ? 0.02 : (value / most).clamp(0.02, 1.0);
    return Align(
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: h,
        child: Container(
          decoration: BoxDecoration(
            color: highlight ? p.accentText : p.accentText.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }

  String _short(String ymd) {
    final List<String> parts = ymd.split('-');
    if (parts.length != 3) return ymd;
    return '${parts[2]}/${parts[1]}';
  }

  // ------------------------------------------------------------------- pieces --

  Widget _sectionTitle(Palette p, T t, String title) => Padding(
        padding: const EdgeInsets.only(bottom: Space.s2, top: 2),
        child: Text(
          title,
          textDirection: t.dir,
          style: TextStyle(color: p.ink2, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      );

  Widget _note(Palette p, T t, String text, {bool bad = false}) => Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: bad ? p.neg.withValues(alpha: 0.4) : p.rim),
        ),
        child: Text(
          text,
          textDirection: t.dir,
          style: TextStyle(color: bad ? p.neg : p.ink2, fontSize: 13, height: 1.5),
        ),
      );

  Widget _card(Palette p, {required Widget child}) => Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: p.rim),
        ),
        child: child,
      );
}
