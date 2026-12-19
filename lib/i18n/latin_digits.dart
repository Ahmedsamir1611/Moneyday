/// Material's own words, with its numbers in the app's digits.
///
/// The app prints Latin digits everywhere: every figure, date and time it
/// draws, and the web build it came from. Material's Arabic localization is
/// the one place that would print ٢٠٢٦ in the middle of a screen of Latin
/// numbers, so its date and number formatters are wrapped and every other
/// member is forwarded untouched. The forwards are generated from the
/// framework's own member list, so a Flutter upgrade that adds a member shows
/// up in the analyzer rather than at runtime.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const String _eastern = '٠١٢٣٤٥٦٧٨٩';
const String _persian = '۰۱۲۳۴۵۶۷۸۹';
const String _latin = '0123456789';

/// Rewrites any Arabic-Indic or Persian digit in [s] as the Latin digit it
/// stands for, and leaves everything else alone.
String toLatinDigits(String s) {
  final StringBuffer b = StringBuffer();
  for (final int rune in s.runes) {
    final String ch = String.fromCharCode(rune);
    final int e = _eastern.indexOf(ch);
    final int p = _persian.indexOf(ch);
    if (e >= 0) {
      b.write(_latin[e]);
    } else if (p >= 0) {
      b.write(_latin[p]);
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

class LatinDigitsMaterialLocalizations implements MaterialLocalizations {
  LatinDigitsMaterialLocalizations(this._inner);

  final MaterialLocalizations _inner;
  @override
  String get openAppDrawerTooltip => _inner.openAppDrawerTooltip;
  @override
  String get backButtonTooltip => _inner.backButtonTooltip;
  @override
  String get clearButtonTooltip => _inner.clearButtonTooltip;
  @override
  String get closeButtonTooltip => _inner.closeButtonTooltip;
  @override
  String get deleteButtonTooltip => _inner.deleteButtonTooltip;
  @override
  String get moreButtonTooltip => _inner.moreButtonTooltip;
  @override
  String get nextMonthTooltip => _inner.nextMonthTooltip;
  @override
  String get previousMonthTooltip => _inner.previousMonthTooltip;
  @override
  String get firstPageTooltip => _inner.firstPageTooltip;
  @override
  String get lastPageTooltip => _inner.lastPageTooltip;
  @override
  String get nextPageTooltip => _inner.nextPageTooltip;
  @override
  String get previousPageTooltip => _inner.previousPageTooltip;
  @override
  String get showMenuTooltip => _inner.showMenuTooltip;
  @override
  String aboutListTileTitle(String applicationName) =>
      _inner.aboutListTileTitle(applicationName);
  @override
  String get licensesPageTitle => _inner.licensesPageTitle;
  @override
  String licensesPackageDetailText(int licenseCount) =>
      _inner.licensesPackageDetailText(licenseCount);
  @override
  String pageRowsInfoTitle(
    int firstRow,
    int lastRow,
    int rowCount,
    bool rowCountIsApproximate,
  ) => _inner.pageRowsInfoTitle(
    firstRow,
    lastRow,
    rowCount,
    rowCountIsApproximate,
  );
  @override
  String get rowsPerPageTitle => _inner.rowsPerPageTitle;
  @override
  String tabLabel({required int tabIndex, required int tabCount}) =>
      _inner.tabLabel(tabIndex: tabIndex, tabCount: tabCount);
  @override
  String selectedRowCountTitle(int selectedRowCount) =>
      _inner.selectedRowCountTitle(selectedRowCount);
  @override
  String get cancelButtonLabel => _inner.cancelButtonLabel;
  @override
  String get closeButtonLabel => _inner.closeButtonLabel;
  @override
  String get continueButtonLabel => _inner.continueButtonLabel;
  @override
  String get copyButtonLabel => _inner.copyButtonLabel;
  @override
  String get cutButtonLabel => _inner.cutButtonLabel;
  @override
  String get scanTextButtonLabel => _inner.scanTextButtonLabel;
  @override
  String get okButtonLabel => _inner.okButtonLabel;
  @override
  String get pasteButtonLabel => _inner.pasteButtonLabel;
  @override
  String get selectAllButtonLabel => _inner.selectAllButtonLabel;
  @override
  String get lookUpButtonLabel => _inner.lookUpButtonLabel;
  @override
  String get searchWebButtonLabel => _inner.searchWebButtonLabel;
  @override
  String get shareButtonLabel => _inner.shareButtonLabel;
  @override
  String get viewLicensesButtonLabel => _inner.viewLicensesButtonLabel;
  @override
  String get anteMeridiemAbbreviation => _inner.anteMeridiemAbbreviation;
  @override
  String get postMeridiemAbbreviation => _inner.postMeridiemAbbreviation;
  @override
  String get timePickerHourModeAnnouncement =>
      _inner.timePickerHourModeAnnouncement;
  @override
  String get timePickerMinuteModeAnnouncement =>
      _inner.timePickerMinuteModeAnnouncement;
  @override
  String get modalBarrierDismissLabel => _inner.modalBarrierDismissLabel;
  @override
  String get menuDismissLabel => _inner.menuDismissLabel;
  @override
  String get drawerLabel => _inner.drawerLabel;
  @override
  String get popupMenuLabel => _inner.popupMenuLabel;
  @override
  String get menuBarMenuLabel => _inner.menuBarMenuLabel;
  @override
  String get dialogLabel => _inner.dialogLabel;
  @override
  String get alertDialogLabel => _inner.alertDialogLabel;
  @override
  String get searchFieldLabel => _inner.searchFieldLabel;
  @override
  String get currentDateLabel => _inner.currentDateLabel;
  @override
  String get selectedDateLabel => _inner.selectedDateLabel;
  @override
  String get scrimLabel => _inner.scrimLabel;
  @override
  String get bottomSheetLabel => _inner.bottomSheetLabel;
  @override
  String scrimOnTapHint(String modalRouteContentName) =>
      _inner.scrimOnTapHint(modalRouteContentName);
  @override
  ScriptCategory get scriptCategory => _inner.scriptCategory;
  @override
  DateTime? parseCompactDate(String? inputString) =>
      _inner.parseCompactDate(inputString);
  @override
  int get firstDayOfWeekIndex => _inner.firstDayOfWeekIndex;
  @override
  String get dateSeparator => _inner.dateSeparator;
  @override
  String get dateHelpText => _inner.dateHelpText;
  @override
  String get selectYearSemanticsLabel => _inner.selectYearSemanticsLabel;
  @override
  String get unspecifiedDate => _inner.unspecifiedDate;
  @override
  String get unspecifiedDateRange => _inner.unspecifiedDateRange;
  @override
  String get dateInputLabel => _inner.dateInputLabel;
  @override
  String get dateRangeStartLabel => _inner.dateRangeStartLabel;
  @override
  String get dateRangeEndLabel => _inner.dateRangeEndLabel;
  @override
  String dateRangeStartDateSemanticLabel(String formattedDate) =>
      _inner.dateRangeStartDateSemanticLabel(formattedDate);
  @override
  String dateRangeEndDateSemanticLabel(String formattedDate) =>
      _inner.dateRangeEndDateSemanticLabel(formattedDate);
  @override
  String get invalidDateFormatLabel => _inner.invalidDateFormatLabel;
  @override
  String get invalidDateRangeLabel => _inner.invalidDateRangeLabel;
  @override
  String get dateOutOfRangeLabel => _inner.dateOutOfRangeLabel;
  @override
  String get saveButtonLabel => _inner.saveButtonLabel;
  @override
  String get datePickerHelpText => _inner.datePickerHelpText;
  @override
  String get dateRangePickerHelpText => _inner.dateRangePickerHelpText;
  @override
  String get calendarModeButtonLabel => _inner.calendarModeButtonLabel;
  @override
  String get inputDateModeButtonLabel => _inner.inputDateModeButtonLabel;
  @override
  String get timePickerDialHelpText => _inner.timePickerDialHelpText;
  @override
  String get timePickerInputHelpText => _inner.timePickerInputHelpText;
  @override
  String get timePickerHourLabel => _inner.timePickerHourLabel;
  @override
  String get timePickerMinuteLabel => _inner.timePickerMinuteLabel;
  @override
  String get invalidTimeLabel => _inner.invalidTimeLabel;
  @override
  String get dialModeButtonLabel => _inner.dialModeButtonLabel;
  @override
  String get inputTimeModeButtonLabel => _inner.inputTimeModeButtonLabel;
  @override
  String get signedInLabel => _inner.signedInLabel;
  @override
  String get hideAccountsLabel => _inner.hideAccountsLabel;
  @override
  String get showAccountsLabel => _inner.showAccountsLabel;
  @override
  String get expandedIconTapHint => _inner.expandedIconTapHint;
  @override
  String get collapsedIconTapHint => _inner.collapsedIconTapHint;
  @override
  String get expansionTileExpandedHint => _inner.expansionTileExpandedHint;
  @override
  String get expansionTileCollapsedHint => _inner.expansionTileCollapsedHint;
  @override
  String get expansionTileExpandedTapHint =>
      _inner.expansionTileExpandedTapHint;
  @override
  String get expansionTileCollapsedTapHint =>
      _inner.expansionTileCollapsedTapHint;
  @override
  String get expandedHint => _inner.expandedHint;
  @override
  String get collapsedHint => _inner.collapsedHint;
  @override
  String get refreshIndicatorSemanticLabel =>
      _inner.refreshIndicatorSemanticLabel;
  @override
  String get keyboardKeyAlt => _inner.keyboardKeyAlt;
  @override
  String get keyboardKeyAltGraph => _inner.keyboardKeyAltGraph;
  @override
  String get keyboardKeyBackspace => _inner.keyboardKeyBackspace;
  @override
  String get keyboardKeyCapsLock => _inner.keyboardKeyCapsLock;
  @override
  String get keyboardKeyChannelDown => _inner.keyboardKeyChannelDown;
  @override
  String get keyboardKeyChannelUp => _inner.keyboardKeyChannelUp;
  @override
  String get keyboardKeyControl => _inner.keyboardKeyControl;
  @override
  String get keyboardKeyDelete => _inner.keyboardKeyDelete;
  @override
  String get keyboardKeyEject => _inner.keyboardKeyEject;
  @override
  String get keyboardKeyEnd => _inner.keyboardKeyEnd;
  @override
  String get keyboardKeyEscape => _inner.keyboardKeyEscape;
  @override
  String get keyboardKeyFn => _inner.keyboardKeyFn;
  @override
  String get keyboardKeyHome => _inner.keyboardKeyHome;
  @override
  String get keyboardKeyInsert => _inner.keyboardKeyInsert;
  @override
  String get keyboardKeyMeta => _inner.keyboardKeyMeta;
  @override
  String get keyboardKeyMetaMacOs => _inner.keyboardKeyMetaMacOs;
  @override
  String get keyboardKeyMetaWindows => _inner.keyboardKeyMetaWindows;
  @override
  String get keyboardKeyNumLock => _inner.keyboardKeyNumLock;
  @override
  String get keyboardKeyNumpad1 => _inner.keyboardKeyNumpad1;
  @override
  String get keyboardKeyNumpad2 => _inner.keyboardKeyNumpad2;
  @override
  String get keyboardKeyNumpad3 => _inner.keyboardKeyNumpad3;
  @override
  String get keyboardKeyNumpad4 => _inner.keyboardKeyNumpad4;
  @override
  String get keyboardKeyNumpad5 => _inner.keyboardKeyNumpad5;
  @override
  String get keyboardKeyNumpad6 => _inner.keyboardKeyNumpad6;
  @override
  String get keyboardKeyNumpad7 => _inner.keyboardKeyNumpad7;
  @override
  String get keyboardKeyNumpad8 => _inner.keyboardKeyNumpad8;
  @override
  String get keyboardKeyNumpad9 => _inner.keyboardKeyNumpad9;
  @override
  String get keyboardKeyNumpad0 => _inner.keyboardKeyNumpad0;
  @override
  String get keyboardKeyNumpadAdd => _inner.keyboardKeyNumpadAdd;
  @override
  String get keyboardKeyNumpadComma => _inner.keyboardKeyNumpadComma;
  @override
  String get keyboardKeyNumpadDecimal => _inner.keyboardKeyNumpadDecimal;
  @override
  String get keyboardKeyNumpadDivide => _inner.keyboardKeyNumpadDivide;
  @override
  String get keyboardKeyNumpadEnter => _inner.keyboardKeyNumpadEnter;
  @override
  String get keyboardKeyNumpadEqual => _inner.keyboardKeyNumpadEqual;
  @override
  String get keyboardKeyNumpadMultiply => _inner.keyboardKeyNumpadMultiply;
  @override
  String get keyboardKeyNumpadParenLeft => _inner.keyboardKeyNumpadParenLeft;
  @override
  String get keyboardKeyNumpadParenRight => _inner.keyboardKeyNumpadParenRight;
  @override
  String get keyboardKeyNumpadSubtract => _inner.keyboardKeyNumpadSubtract;
  @override
  String get keyboardKeyPageDown => _inner.keyboardKeyPageDown;
  @override
  String get keyboardKeyPageUp => _inner.keyboardKeyPageUp;
  @override
  String get keyboardKeyPower => _inner.keyboardKeyPower;
  @override
  String get keyboardKeyPowerOff => _inner.keyboardKeyPowerOff;
  @override
  String get keyboardKeyPrintScreen => _inner.keyboardKeyPrintScreen;
  @override
  String get keyboardKeyScrollLock => _inner.keyboardKeyScrollLock;
  @override
  String get keyboardKeySelect => _inner.keyboardKeySelect;
  @override
  String get keyboardKeyShift => _inner.keyboardKeyShift;
  @override
  String get keyboardKeySpace => _inner.keyboardKeySpace;

  @override
  String formatDecimal(int number) =>
      toLatinDigits(_inner.formatDecimal(number));

  @override
  String formatMinute(TimeOfDay timeOfDay) =>
      toLatinDigits(_inner.formatMinute(timeOfDay));

  @override
  String formatYear(DateTime date) => toLatinDigits(_inner.formatYear(date));

  @override
  String formatCompactDate(DateTime date) =>
      toLatinDigits(_inner.formatCompactDate(date));

  @override
  String formatShortDate(DateTime date) =>
      toLatinDigits(_inner.formatShortDate(date));

  @override
  String formatMediumDate(DateTime date) =>
      toLatinDigits(_inner.formatMediumDate(date));

  @override
  String formatFullDate(DateTime date) =>
      toLatinDigits(_inner.formatFullDate(date));

  @override
  String formatMonthYear(DateTime date) =>
      toLatinDigits(_inner.formatMonthYear(date));

  @override
  String formatShortMonthDay(DateTime date) =>
      toLatinDigits(_inner.formatShortMonthDay(date));

  @override
  String formatHour(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) => toLatinDigits(
    _inner.formatHour(timeOfDay, alwaysUse24HourFormat: alwaysUse24HourFormat),
  );

  @override
  String formatTimeOfDay(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) => toLatinDigits(
    _inner.formatTimeOfDay(
      timeOfDay,
      alwaysUse24HourFormat: alwaysUse24HourFormat,
    ),
  );

  @override
  String remainingTextFieldCharacterCount(int remaining) =>
      toLatinDigits(_inner.remainingTextFieldCharacterCount(remaining));
  // Declared in the framework with a default body, so the generator skipped
  // them; they are forwarded here so the whole surface is covered.
  @override
  TimeOfDayFormat timeOfDayFormat({bool alwaysUse24HourFormat = false}) =>
      _inner.timeOfDayFormat(alwaysUse24HourFormat: alwaysUse24HourFormat);

  @override
  List<String> get narrowWeekdays => _inner.narrowWeekdays;

  @override
  String get reorderItemDown => _inner.reorderItemDown;

  @override
  String get reorderItemLeft => _inner.reorderItemLeft;

  @override
  String get reorderItemRight => _inner.reorderItemRight;

  @override
  String get reorderItemUp => _inner.reorderItemUp;

  @override
  String get reorderItemToStart => _inner.reorderItemToStart;

  @override
  String get reorderItemToEnd => _inner.reorderItemToEnd;
}

class LatinDigitsLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const LatinDigitsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      GlobalMaterialLocalizations.delegate.isSupported(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) async =>
      LatinDigitsMaterialLocalizations(
        await GlobalMaterialLocalizations.delegate.load(locale),
      );

  @override
  bool shouldReload(LatinDigitsLocalizationsDelegate old) => false;
}
