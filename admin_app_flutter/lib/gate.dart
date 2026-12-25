/// The three screens in front of the panel: sign in, a refusal, and the
/// seconds between them. Nothing here is a shell - the sign-in is Google's own
/// picker on the phone and the project's OAuth redirect in a browser.
library;

import 'package:flutter/material.dart';

import 'auth.dart';
import 'design/tokens.dart';
import 'shell.dart';

class GateScreen extends StatelessWidget {
  const GateScreen({super.key, required this.gate});

  final AdminGate gate;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Palette p = dark ? Palette.dark : Palette.light;
    final T t = T(gate.ar);
    final bool waiting =
        gate.phase == GatePhase.boot || gate.phase == GatePhase.busy;

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Radii.hero),
                      child: Image.asset('assets/icon.png', width: 64, height: 64),
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Moneyday Admin',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: Space.s2),
                  if (gate.phase == GatePhase.notAdmin) ...<Widget>[
                    Text(
                      t.notAdminTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: Space.s2),
                    Text(
                      t.notAdminBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.ink2, fontSize: 13.5, height: 1.5),
                    ),
                  ] else ...<Widget>[
                    Text(
                      waiting ? t.checkingAccount : t.gateBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.ink2, fontSize: 13.5, height: 1.5),
                    ),
                  ],
                  const SizedBox(height: Space.s5),
                  if (waiting)
                    Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: kAccent),
                      ),
                    )
                  else if (gate.phase == GatePhase.notAdmin)
                    _Quiet(
                      p: p,
                      label: t.signOut,
                      onTap: () => gate.signOut(),
                    )
                  else ...<Widget>[
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () => gate.signIn(),
                        style: FilledButton.styleFrom(
                          backgroundColor: kAccent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.tile),
                          ),
                        ),
                        child: Text(
                          t.signIn,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    if (gate.error.isNotEmpty) ...<Widget>[
                      const SizedBox(height: Space.s3),
                      Text(
                        gate.error,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.ink2, fontSize: 12.5, height: 1.4),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet({required this.p, required this.label, required this.onTap});
  final Palette p;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onTap,
        child: Text(label, style: TextStyle(color: p.ink2, fontSize: 14)),
      ),
    );
  }
}
