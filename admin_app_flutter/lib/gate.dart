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
                    SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => gate.signOut(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.ink,
                          side: BorderSide(color: p.rim),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.tile),
                          ),
                        ),
                        child: Text(
                          t.signOut,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    )
                  else ...<Widget>[
                    _GoogleButton(
                      t: t,
                      p: p,
                      busy: gate.busyButton,
                      onTap: () => gate.signIn(),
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


/// Google's own button, to their spec rather than a tinted pill: the official
/// four-colour G on the leading side with clear space around it, a white
/// surface that reads on both themes, and the label in the same weight as any
/// first-class action. In Arabic the mark moves to the right with the label,
/// because the row takes the paragraph direction.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.t, required this.p, required this.busy, required this.onTap});

  final T t;
  final Palette p;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Radii.tile),
        child: InkWell(
          onTap: busy ? null : onTap,
          borderRadius: BorderRadius.circular(Radii.tile),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.tile),
              border: Border.all(color: p.bright ? const Color(0xFFDADCE0) : Colors.transparent),
            ),
            padding: const EdgeInsets.symmetric(horizontal: Space.s4),
            child: Row(
              textDirection: t.dir,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Image.asset('assets/google_g.png', width: 20, height: 20),
                const SizedBox(width: Space.s3),
                if (busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF1F1F1F)),
                  )
                else
                  Text(
                    t.signIn,
                    style: const TextStyle(
                      color: Color(0xFF1F1F1F),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
