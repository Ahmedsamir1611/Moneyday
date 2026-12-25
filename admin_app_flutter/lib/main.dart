import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth.dart';
import 'data.dart';
import 'design/tokens.dart';
import 'gate.dart';
import 'shell.dart';
import 'supabase_admin.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startSupabase();
  runApp(const AdminApp());
}

class AdminApp extends StatefulWidget {
  const AdminApp({super.key, this.ar = false, this.forceBright, this.fixedPhase, this.busyButton = false, this.overviewOverride});

  /// Arabic mirrors the layout and switches the digits. The signed-in admin's
  /// own language decides this in the real app; the shell takes it as a value
  /// so a capture can show both.
  final bool ar;

  /// Null follows the system, which is what ships.
  final bool? forceBright;

  /// A gate frozen at a phase, for captures. Null is the real app.
  final GatePhase? fixedPhase;

  /// Capture only: the Google button drawn in its waiting state.
  final bool busyButton;

  /// Capture only: the overview's numbers, taken from the server and handed in
  /// so the screen can be photographed without a session.
  final OverviewData? overviewOverride;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  AdminGate? _gate;

  @override
  void initState() {
    super.initState();
    _gate = widget.fixedPhase == null
        ? (AdminGate()..addListener(_redraw))
        : AdminGate.capture(widget.fixedPhase!, ar: widget.ar, busyButton: widget.busyButton);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _gate?.removeListener(_redraw);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AdminGate gate = _gate!;
    final bool ar = widget.fixedPhase == null ? gate.ar : widget.ar;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Moneyday Admin',
      locale: Locale(ar ? 'ar' : 'en'),
      supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _theme(Palette.light, ar),
      darkTheme: _theme(Palette.dark, ar),
      themeMode: widget.forceBright == null
          ? ThemeMode.system
          : (widget.forceBright! ? ThemeMode.light : ThemeMode.dark),
      home: gate.phase == GatePhase.admin
          ? AdminShell(
              ar: ar,
              load: widget.overviewOverride != null
                  ? () async => widget.overviewOverride!
                  : (widget.fixedPhase == null
                      ? AdminData(Supabase.instance.client).overview
                      : null),
              data: widget.fixedPhase == null
                  ? AdminData(Supabase.instance.client)
                  : null,
              meId: widget.fixedPhase == null
                  ? Supabase.instance.client.auth.currentUser?.id
                  : null,
            )
          : GateScreen(gate: gate),
    );
  }

  ThemeData _theme(Palette p, bool ar) {
    final String family = ar ? 'PlexArabic' : 'Plex';
    return ThemeData(
      useMaterial3: true,
      brightness: p.bright ? Brightness.light : Brightness.dark,
      scaffoldBackgroundColor: p.canvas,
      fontFamily: family,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kAccent,
        brightness: p.bright ? Brightness.light : Brightness.dark,
      ).copyWith(surface: p.surface),
      splashFactory: NoSplash.splashFactory,
    );
  }
}
