/// Settings: the single app_config row, and the audit row every save writes.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design/tokens.dart';
import 'shell.dart';

class ConfigRow {
  const ConfigRow({
    required this.maintenance,
    required this.maintenanceEn,
    required this.maintenanceAr,
    required this.bannerOn,
    required this.bannerEn,
    required this.bannerAr,
    required this.signupsOpen,
    required this.minCode,
  });

  final bool maintenance;
  final String maintenanceEn;
  final String maintenanceAr;
  final bool bannerOn;
  final String bannerEn;
  final String bannerAr;
  final bool signupsOpen;
  final int minCode;

  static ConfigRow from(Map<String, dynamic> m) => ConfigRow(
        maintenance: m['maintenance'] == true,
        maintenanceEn: (m['maintenance_en'] as String?) ?? '',
        maintenanceAr: (m['maintenance_ar'] as String?) ?? '',
        bannerOn: m['banner_on'] == true,
        bannerEn: (m['banner_en'] as String?) ?? '',
        bannerAr: (m['banner_ar'] as String?) ?? '',
        signupsOpen: m['signups_open'] == true,
        minCode: (m['min_supported_code'] as int?) ?? 0,
      );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.p,
    required this.t,
    this.read,
    this.save,
    this.header,
  });

  final Palette p;
  final T t;
  final Future<(ConfigRow?, String?)> Function()? read;
  final Future<String?> Function(ConfigRow next)? save;
  final Widget? header;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ConfigRow? _row;
  bool _loading = false;
  bool _busy = false;
  String? _error;
  String? _saved;

  bool _maintenance = false;
  bool _banner = false;
  bool _signups = false;
  int _minCode = 0;
  final TextEditingController _mEn = TextEditingController();
  final TextEditingController _mAr = TextEditingController();
  final TextEditingController _bEn = TextEditingController();
  final TextEditingController _bAr = TextEditingController();
  late final TextEditingController _minCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.read != null) _load();
  }

  @override
  void dispose() {
    _mEn.dispose();
    _mAr.dispose();
    _bEn.dispose();
    _bAr.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final Future<(ConfigRow?, String?)> Function()? read = widget.read;
    if (read == null || _loading) return;
    setState(() => _loading = true);
    final (ConfigRow? row, String? err) = await read();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
      _row = row;
      if (row != null) {
        _maintenance = row.maintenance;
        _banner = row.bannerOn;
        _signups = row.signupsOpen;
        _minCode = row.minCode;
        _mEn.text = row.maintenanceEn;
        _mAr.text = row.maintenanceAr;
        _bEn.text = row.bannerEn;
        _bAr.text = row.bannerAr;
        // Zero means no minimum, and Arabic-Indic zero is a dot: the field
        // says "no minimum" in words instead of drawing a speck.
        _minCtrl.text = row.minCode > 0 ? localizeDigits('${row.minCode}', ar: widget.t.ar) : '';
      }
    });
  }

  Future<void> _save() async {
    final Future<String?> Function(ConfigRow next)? save = widget.save;
    if (save == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _saved = null;
    });
    final String? err = await save(ConfigRow(
      maintenance: _maintenance,
      maintenanceEn: _mEn.text.trim(),
      maintenanceAr: _mAr.text.trim(),
      bannerOn: _banner,
      bannerEn: _bEn.text.trim(),
      bannerAr: _bAr.text.trim(),
      signupsOpen: _signups,
      minCode: _minCode,
    ));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      _saved = err == null ? widget.t.savedToServer : null;
    });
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
        else if (_row == null && _loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: Text(t.reading, style: TextStyle(color: p.ink3, fontSize: 12.5)),
          ),
        if (_row != null) ...<Widget>[
          _card(p, <Widget>[
            _switchRow(p, t.maintenance, _maintenance, (bool v) => setState(() => _maintenance = v)),
            _textRow(p, _mEn, t.maintEn),
            _textRow(p, _mAr, t.maintAr),
          ]),
          _card(p, <Widget>[
            _switchRow(p, t.banner, _banner, (bool v) => setState(() => _banner = v)),
            _textRow(p, _bEn, t.stripEn),
            _textRow(p, _bAr, t.stripAr),
          ]),
          // The signups switch is deliberately not drawn. The main app reads
          // the column into its config model and nothing acts on it, so the
          // switch changed nothing while looking like it did. The column and
          // the field stay, and a save still writes back the value it loaded,
          // so hiding it changes no data. It comes back only if signups are
          // enforced on the server.
          _card(p, <Widget>[
            Row(
              textDirection: t.dir,
              children: <Widget>[
                Expanded(child: Text(t.minCode, style: TextStyle(color: p.ink, fontSize: 14))),
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: _minCtrl,
                    keyboardType: TextInputType.number,
                    // start, not end: in Arabic the start edge is the right one.
                    textAlign: TextAlign.start,
                    textDirection: t.dir,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]')),
                    ],
                    style: TextStyle(color: p.ink, fontSize: 15, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: t.noMinimum,
                      hintStyle: TextStyle(color: p.ink3, fontSize: 11.5, fontWeight: FontWeight.w400),
                      filled: true,
                      fillColor: p.surface2,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.tile),
                        borderSide: BorderSide(color: p.ring),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.tile),
                        borderSide: BorderSide(color: p.ring),
                      ),
                    ),
                    onChanged: (String v) {
                      final String latin = v.replaceAllMapped(
                          RegExp('[٠-٩]'), (Match m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}');
                      _minCode = latin.isEmpty ? 0 : (int.tryParse(latin) ?? 0);
                    },
                  ),
                ),
              ],
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
            child: SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: kAccent,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: p.surface2,
                  disabledForegroundColor: p.ink3,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.tile)),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                      )
                    : Text(t.save, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          if (_saved != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
              child: Text(_saved!, style: TextStyle(color: p.pos, fontSize: 12.5)),
            ),
        ],
      ],
    );
  }

  Widget _card(Palette p, List<Widget> children) => Padding(
        padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
        child: Container(
          padding: const EdgeInsets.all(Space.s4),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: p.ring),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      );

  /// One switch for every row: accent track when on, muted surface when off,
  /// the same white thumb and the same size in both states.
  Widget _switchRow(Palette p, String label, bool value, ValueChanged<bool> onChanged) => Row(
        textDirection: widget.t.dir,
        children: <Widget>[
          Expanded(child: Text(label, style: TextStyle(color: p.ink, fontSize: 14))),
          Switch(
            value: value,
            onChanged: onChanged,
            thumbColor: const WidgetStatePropertyAll<Color>(Colors.white),
            trackColor: WidgetStateProperty.resolveWith<Color>(
              (Set<WidgetState> s) => s.contains(WidgetState.selected) ? kAccent : p.surface2,
            ),
            trackOutlineColor: WidgetStateProperty.resolveWith<Color>(
              (Set<WidgetState> s) => s.contains(WidgetState.selected) ? kAccent : p.ring,
            ),
          ),
        ],
      );

  Widget _textRow(Palette p, TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: Space.s2),
        child: TextField(
          controller: c,
          textDirection: widget.t.dir,
          style: TextStyle(color: p.ink, fontSize: 13.5),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(color: p.ink3, fontSize: 12.5),
            isDense: true,
            filled: true,
            fillColor: p.surface2,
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
      );
}
