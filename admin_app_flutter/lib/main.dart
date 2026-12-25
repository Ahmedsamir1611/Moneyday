import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'design/tokens.dart';
import 'shell.dart';

void main() => runApp(const AdminApp());

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, this.ar = false, this.forceBright});

  /// Arabic mirrors the layout and switches the digits. The signed-in admin's
  /// own language decides this in the real app; the shell takes it as a value
  /// so a capture can show both.
  final bool ar;

  /// Null follows the system, which is what ships.
  final bool? forceBright;

  @override
  Widget build(BuildContext context) {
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
      themeMode: forceBright == null
          ? ThemeMode.system
          : (forceBright! ? ThemeMode.light : ThemeMode.dark),
      home: AdminShell(ar: ar),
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
