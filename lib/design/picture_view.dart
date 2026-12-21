/// One picture, the size of the screen, with Save and Cancel.
///
/// A receipt attached to a movement is a 56px tile on the page, which is
/// enough to know there is one and not enough to read it. Tapping it opens
/// this: the bytes the app already holds, filling the frame, and two ways out -
/// Save puts a copy in the phone's own pictures, Cancel closes it.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/attachments.dart';
import '../i18n/strings.dart';
import '../design/theme.dart';
import '../design/tokens.dart';

Future<void> showPictureView(
  BuildContext context, {
  required Uint8List bytes,
  required Palette p,
  required MoneyStrings t,
  String title = '',
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: t.cancel,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (BuildContext c, Animation<double> a, Animation<double> s) =>
        _PictureView(bytes: bytes, p: p, t: t, title: title),
    transitionBuilder:
        (
          BuildContext c,
          Animation<double> a,
          Animation<double> s,
          Widget child,
        ) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(
              CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        ),
  );
}

class _PictureView extends StatefulWidget {
  const _PictureView({
    required this.bytes,
    required this.p,
    required this.t,
    required this.title,
  });

  final Uint8List bytes;
  final Palette p;
  final MoneyStrings t;
  final String title;

  @override
  State<_PictureView> createState() => _PictureViewState();
}

class _PictureViewState extends State<_PictureView> {
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final String? error = await savePictureToDevice(widget.bytes);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          error == null || error.isEmpty
              ? widget.t.photoSaved
              : '${widget.t.photoSaveFailed} · $error',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (error == null || error.isEmpty) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    return Directionality(
      textDirection: widget.t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.title.isEmpty
                            ? widget.t.photoViewTitle
                            : widget.title,
                        style: MoneyText.base(
                          p,
                          size: 15,
                          w: FontWeight.w600,
                          color: Colors.white,
                          height: 1.2,
                          tracking: 0,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white,
                      tooltip: widget.t.cancel,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image.memory(
                      widget.bytes,
                      fit: BoxFit.contain,
                      errorBuilder:
                          (BuildContext c, Object e, StackTrace? s) => Text(
                            widget.t.photoSaveFailed,
                            style: MoneyText.base(
                              p,
                              size: 13,
                              color: Colors.white70,
                              height: 1.3,
                              tracking: 0,
                            ),
                          ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(widget.t.cancel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: kAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(widget.t.save),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
