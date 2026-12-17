import 'package:flutter/foundation.dart';

/// Whether a screen has a bar docked at the bottom of the shell, above the tab
/// bar. The shell's add button sits in that same place, so while a bar is there
/// the button has to be gone: on Activity it used to sit on top of the
/// selection bar and cover the delete control, which made the trash untappable.
///
/// A screen with a docked bar says so here for as long as the bar is up, and
/// says nothing when it is not, so no other screen has to know about it.
final ValueNotifier<bool> dockedBarVisible = ValueNotifier<bool>(false);

/// True while a list on the current tab is moving. The floating add button
/// steps aside while it is: content never has to clear a button that is not
/// there, and the button comes back the moment the list stops.
final ValueNotifier<bool> listScrolling = ValueNotifier<bool>(false);
