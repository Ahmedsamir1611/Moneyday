/// Releases: what is published, and the one write that publishes more.
///
/// Nothing here deletes. Publish and flip is the whole vocabulary of this
/// screen; destructive work stays on the laptop build.
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'data.dart';
import 'supabase_admin.dart';
import 'design/tokens.dart';
import 'shell.dart';
import 'users_screen.dart' show formatDay;

class ReleasesScreen extends StatefulWidget {
  const ReleasesScreen({
    super.key,
    required this.p,
    required this.t,
    this.read,
    this.publish,
    this.header,
  });

  final Palette p;
  final T t;

  /// The list, and the publish call, handed in by the shell so a capture can
  /// draw the same screen from the real rows.
  final Future<(List<ReleaseRow>, String?)> Function()? read;
  final Future<String?> Function({
    required String versionName,
    required int versionCode,
    required Uint8List bytes,
    String? notesEn,
    String? notesAr,
    void Function(String step)? onStep,
  })? publish;
  final Widget? header;

  @override
  State<ReleasesScreen> createState() => _ReleasesScreenState();
}

class _ReleasesScreenState extends State<ReleasesScreen> {
  List<ReleaseRow> _rows = <ReleaseRow>[];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.read != null) _load();
  }

  Future<void> _load() async {
    final Future<(List<ReleaseRow>, String?)> Function()? read = widget.read;
    if (read == null || _loading) return;
    setState(() => _loading = true);
    final (List<ReleaseRow> rows, String? err) = await read();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _rows = rows;
      _error = err;
    });
  }


  /// Shares one release's public address through the phone's own share sheet.
  Future<void> _share(ReleaseRow r, AdminStrings t) async {
    final String url =
        '$kSupabaseUrl/storage/v1/object/public/releases/${r.apkPath}';
    final String text = t.ar
        ? 'موني داي ${r.versionName}\n$url'
        : 'Moneyday ${r.versionName}\n$url';
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Moneyday ${r.versionName}'));
    } catch (_) {
      // A phone with no share target is not an error worth a banner.
    }
  }

  Future<void> _openPublish() async {
    final String? err = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: widget.p.sheet,
      builder: (BuildContext c) => _PublishSheet(
        p: widget.p,
        t: widget.t,
        publish: widget.publish,
      ),
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
    } else {
      await _load();
    }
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
            child: Text(t.noRelease, style: TextStyle(color: p.ink2, fontSize: 13)),
          ),
        for (final ReleaseRow r in _rows)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.page, Space.s3, Space.page, 0),
            child: Container(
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
                    textDirection: t.dir,
                    children: <Widget>[
                      Text(
                        // Identifier, not a quantity: Latin digits in both.
                        '${r.versionName}+${r.versionCode}',
                        style: TextStyle(color: p.ink, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: Space.s2),
                      if (r.current)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: kAccentTint.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(t.currentBadge,
                              style: TextStyle(color: kAccentTint, fontSize: 10.5, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                  const SizedBox(height: Space.s2),
                  Text(
                    '${formatDay(r.publishedAt, t)} · ${t.size} ${formatBytes(r.sizeBytes, t)}',
                    textDirection: t.dir,
                    style: TextStyle(color: p.ink3, fontSize: 11.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    r.sha256.length > 16 ? '${r.sha256.substring(0, 16)}…' : r.sha256,
                    style: TextStyle(color: p.ink3, fontSize: 11),
                  ),
                  const SizedBox(height: Space.s2),
                  // His: one control that hands this build to anyone. It shares
                  // the file's public address, so the person on the other end
                  // downloads it from the bucket and nothing passes through the
                  // phone that shares it.
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: r.apkPath.isEmpty ? null : () => _share(r, t),
                      icon: const Icon(Icons.ios_share_rounded, size: 16),
                      label: Text(t.shareApk, style: const TextStyle(fontSize: 12.5)),
                      style: TextButton.styleFrom(
                        foregroundColor: kAccentTint,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, Space.cardGap, Space.page, 0),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: widget.publish == null ? null : _openPublish,
              style: FilledButton.styleFrom(
                backgroundColor: kAccent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: p.surface2,
                disabledForegroundColor: p.ink3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.tile)),
              ),
              child: Text(t.publish,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ],
    );
  }
}

class _PublishSheet extends StatefulWidget {
  const _PublishSheet({required this.p, required this.t, this.publish});
  final Palette p;
  final T t;
  final Future<String?> Function({
    required String versionName,
    required int versionCode,
    required Uint8List bytes,
    String? notesEn,
    String? notesAr,
    void Function(String step)? onStep,
  })? publish;

  @override
  State<_PublishSheet> createState() => _PublishSheetState();
}

class _PublishSheetState extends State<_PublishSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _notesEn = TextEditingController();
  final TextEditingController _notesAr = TextEditingController();
  String? _fileName;
  Uint8List? _bytes;
  String _step = '';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _notesEn.dispose();
    _notesAr.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['apk'],
    );
    if (picked.isEmpty) return;
    final PlatformFile f = picked.first;
    final Uint8List bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() {
      _fileName = f.name;
      _bytes = bytes;
    });
  }

  Future<void> _run() async {
    final Future<String?> Function({
      required String versionName,
      required int versionCode,
      required Uint8List bytes,
      String? notesEn,
      String? notesAr,
      void Function(String step)? onStep,
    })? publish = widget.publish;
    if (publish == null) return;
    final String name = _name.text.trim();
    final int? code = int.tryParse(_code.text.trim());
    if (name.isEmpty || code == null || _bytes == null) {
      setState(() => _error = widget.t.publishNeeds);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final String? err = await publish(
      versionName: name,
      versionCode: code,
      bytes: _bytes!,
      notesEn: _notesEn.text.trim(),
      notesAr: _notesAr.text.trim(),
      onStep: (String s) {
        if (mounted) setState(() => _step = s);
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      if (err == null) _step = '';
    });
    if (err == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final T t = widget.t;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        Space.s5,
        Space.page,
        MediaQuery.of(context).viewInsets.bottom + Space.s5,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(t.publish, style: TextStyle(color: p.ink, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: Space.s4),
          _field(p, t, _name, t.versionName, keyboard: TextInputType.text),
          const SizedBox(height: Space.s3),
          _field(p, t, _code, t.versionCode, keyboard: TextInputType.number),
          const SizedBox(height: Space.s3),
          OutlinedButton(
            onPressed: _busy ? null : _pick,
            style: OutlinedButton.styleFrom(
              foregroundColor: p.ink,
              side: BorderSide(color: p.rim),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.tile)),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: Text(_fileName ?? t.pickApk, style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(height: Space.s3),
          _field(p, t, _notesEn, t.notesEn),
          const SizedBox(height: Space.s3),
          _field(p, t, _notesAr, t.notesAr),
          if (_error != null) ...<Widget>[
            const SizedBox(height: Space.s3),
            Text(_error!, style: TextStyle(color: p.neg, fontSize: 12.5, height: 1.45)),
          ],
          if (_busy && _step.isNotEmpty) ...<Widget>[
            const SizedBox(height: Space.s3),
            Text(stepLabel(_step, t), style: TextStyle(color: p.ink2, fontSize: 12.5)),
          ],
          const SizedBox(height: Space.s4),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _run,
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
                  : Text(t.publish, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(Palette p, T t, TextEditingController c, String label,
      {TextInputType keyboard = TextInputType.text}) {
    return TextField(
      controller: c,
      keyboardType: keyboard,
      textDirection: t.dir,
      style: TextStyle(color: p.ink, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: p.ink3, fontSize: 13),
        filled: true,
        fillColor: p.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.tile),
          borderSide: BorderSide(color: p.ring),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.tile),
          borderSide: BorderSide(color: p.ring),
        ),
      ),
    );
  }
}

String stepLabel(String step, T t) {
  switch (step) {
    case 'upload':
      return t.stepUpload;
    case 'copy':
      return t.stepCopy;
    case 'record':
      return t.stepRecord;
    case 'verify':
      return t.stepVerify;
    case 'flip':
      return t.stepFlip;
    case 'audit':
      return t.stepAudit;
    default:
      return step;
  }
}

String formatBytes(int bytes, T t) {
  final double mb = bytes / (1024 * 1024);
  // Arabic says the unit in Arabic: a Latin "MB" next to Arabic-Indic digits is
  // exactly the leftover he catches.
  return localizeDigits(mb.toStringAsFixed(1), ar: t.ar) + (t.ar ? ' ميجابايت' : ' MB');
}
