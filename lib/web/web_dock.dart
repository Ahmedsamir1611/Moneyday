import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../design/theme.dart';
import '../design/tokens.dart';

/// The phone's pill, stood on its side and floated off the leading edge: the
/// same control in the same place, big enough to read as a control rather than
/// a sliver. The add button rides above it, and both mirror in Arabic because
/// everything here is directional.
class WebDock extends StatelessWidget {
  const WebDock({
    super.key,
    required this.labels,
    required this.icons,
    required this.index,
    required this.onChanged,
    required this.onAdd,
    required this.addLabel,
  });

  final List<String> labels;
  final List<IconData> icons;
  final int index;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    final Palette p = MoneyScope.of(context).palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _AddButton(p: p, onTap: onAdd, label: addLabel),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              width: 72,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: p.dock.withValues(alpha: 0.74),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.ring),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 50,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < icons.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: 8),
                    _DockButton(
                      icon: icons[i],
                      label: labels[i],
                      selected: i == index,
                      onTap: () => onChanged(i),
                      p: p,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DockButton extends StatefulWidget {
  const _DockButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.p,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Palette p;

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final Palette p = widget.p;
    final bool on = widget.selected;
    return Tooltip(
      message: widget.label,
      waitDuration: const Duration(milliseconds: 420),
      child: Semantics(
        button: true,
        selected: on,
        label: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: widget.onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: on
                    ? kAccent
                    : (_hover ? p.surface2 : Colors.transparent),
                borderRadius: BorderRadius.circular(999),
                boxShadow: on
                    ? <BoxShadow>[
                        BoxShadow(
                          color: kAccent.withValues(alpha: 0.45),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                widget.icon,
                size: 26,
                color: on ? Colors.white : (_hover ? p.ink : p.ink3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatefulWidget {
  const _AddButton({required this.p, required this.onTap, required this.label});

  final Palette p;
  final VoidCallback onTap;
  final String label;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.label,
      waitDuration: const Duration(milliseconds: 420),
      child: Semantics(
        button: true,
        label: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: widget.onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: kAccent,
                borderRadius: BorderRadius.circular(18),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: kAccent.withValues(alpha: _hover ? 0.60 : 0.45),
                    blurRadius: _hover ? 30 : 24,
                    spreadRadius: -4,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(Icons.add_rounded, size: 26, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
