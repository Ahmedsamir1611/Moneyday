import '../data/format.dart';

/// Copy for the two screens.
///
/// Arabic is the web app's own wording, read out of the served bundle's ar
/// dictionary (tabShort, leftToSpend, ringTitle, otherLabel and so on), not
/// written fresh here. Two strings are still ours because the bundle has no
/// equivalent: [demoNote] and [nextBatch], both developer notes on screen.

class MoneyStrings {
  const MoneyStrings(this.lang);
  final String lang;
  bool get ar => lang == 'ar';

  String get home => ar ? 'الرئيسية' : 'Home';

  /// Shown only when the ledger on this phone is sealed and its key cannot open
  /// it. It must never read as "no data": the rows are still on the device.
  /// The phone could not write its own copy. This is not the network and it is
  /// not a slow save: the rows are on the screen and not on the device, so it
  /// says that plainly, offers the one thing that can fix it, and stays until a
  /// save lands.
  String get notSavedOnPhone => ar
      ? 'مش متسجل على التليفون. آخر تغييراتك لسه مش على الجهاز، ولو قفلت التطبيق ممكن تضيع.'
      : 'Not saved on this phone. Your last changes are not on the device yet, and closing the app can lose them.';
  String get retrySave => ar ? 'جرّب تاني' : 'Try again';

  String get ledgerLocked => ar
      ? 'النسخة اللي على التليفون مقفولة ومفتاحها مش متاح دلوقتي. بياناتك موجودة عليه ومش اتمسحت، وهتفتح لما المفتاح يرجع.'
      : 'The copy on this phone is locked and its key is not available right now. Your data is still on the device and has not been deleted; it will open when the key is back.';
  String get activity => ar ? 'الحركات' : 'Activity';
  String get analysis => ar ? 'التحليل' : 'Analysis';
  String get bills => ar ? 'الفواتير' : 'Bills';
  String get budgets => ar ? 'الميزانية' : 'Budget';
  String get accounts => ar ? 'الحسابات' : 'Accounts';

  String get leftToSpend => ar ? 'فاضل تصرفه' : 'Left to spend';

  /// What is left of the month's money. "أكتر من الداخل" read as "more than
  /// the income", which is not what the number means: it is what remains.
  String get leftOver => ar ? 'الباقي' : 'Left over';
  String get income => ar ? 'الداخل' : 'Income';
  String get spent => ar ? 'المصروف' : 'Spent';
  String get balance => ar ? 'الرصيد' : 'Balance';
  String get currency => ar ? 'ج.م' : 'EGP';

  /// The label over the currency picker. 'العملة' is the ordinary word; the
  /// web app has no such control, so there was no shipped string to take.
  String get currencyLabel => ar ? 'العملة' : 'Currency';

  /// The day his month starts on. 1 is the calendar month; any other day moves
  /// the boundary, and every screen that speaks in months follows it.
  String get monthStartLabel => ar ? 'بداية الشهر' : 'Month starts on';

  String dayOfMonth(int day) => localizeDigits(ar ? 'يوم $day' : 'Day $day');

  String get monthStartBody => ar
      ? 'الشهر عندك من اليوم ده للشهر اللي بعده. يوم 1 يعني الشهر الميلادي.'
      : 'Your month runs from this day to the day before it in the next one. Day 1 is the calendar month.';

  /// Over the totals of accounts held in another currency, under the main one.
  String get alsoHeld => ar ? 'كمان معاك' : 'Also held';

  /// The bank picker in the add-account sheet.
  String get bankLabel => ar ? 'البنك' : 'Bank';
  String get chooseBank => ar ? 'اختار بنك' : 'Choose a bank';
  String get otherBank => ar ? 'بنك تاني' : 'Another bank';
  String get newBankNameHint =>
      ar ? 'اسم البنك أو التطبيق' : 'The bank or app name';

  /// The label over the country picker.
  String get countryLabel => ar ? 'البلد' : 'Country';

  /// The label over the country and currency pair, since one label sits over
  /// both fields.
  String get countryCurrencyLabel =>
      ar ? 'البلد والعملة' : 'Country and currency';

  String get expense => ar ? 'مصروف' : 'Expense';
  String get incomeOne => ar ? 'دخل' : 'Income';
  String get transfer => ar ? 'تحويل' : 'Transfer';

  String get goal => ar ? 'الأهداف' : 'Goals';
  String get addGoal => ar ? 'أضف هدف' : 'Add goal';
  String get editGoal => ar ? 'عدّل الهدف' : 'Edit goal';
  String get goalName => ar ? 'اسم الهدف' : 'Goal name';
  String get goalNamePlaceholder => ar ? 'طوارئ، سفرة' : 'Emergency fund, trip';
  String get goalTarget => ar ? 'المطلوب' : 'Target';
  String get goalSaved => ar ? 'اتحوش منه' : 'Saved so far';
  String get noGoals => ar
      ? 'لسه مفيش أهداف. المبلغ المطلوب واللي اتحوش كفاية.'
      : 'No goals yet. A target and what you have saved is enough.';
  String get goalDone => ar ? 'وصلت' : 'Reached';
  String get errGoalName => ar ? 'اكتب اسم الهدف.' : 'Give the goal a name.';
  String get ofLabel => ar ? 'من' : 'of';
  String get whereItWent => ar ? 'فلوسك راحت فين' : 'Where it went';
  String get otherLabel => ar ? 'تصنيفات تانية' : 'Other categories';
  String get budgetTitle => ar ? 'الميزانية' : 'Budgets';

  String get search => ar ? 'دوّر' : 'Search';
  String get all => ar ? 'الكل' : 'All';
  String get expenses => ar ? 'مصروف' : 'Expenses';
  String get incomes => ar ? 'دخل' : 'Income';
  String get transfers => ar ? 'تحويل' : 'Transfers';
  String get allAccounts => ar ? 'كل الحسابات' : 'All accounts';
  String get today => ar ? 'النهاردة' : 'Today';
  String get yesterday => ar ? 'امبارح' : 'Yesterday';
  String get daily => ar ? 'متوسط اليوم' : 'Daily average';
  String daysLeft(int n) => localizeDigits(ar ? '$n يوم فاضل' : '$n days left');

  // Analysis, from the app's own dictionary (anFlow, anNet, anSavings...).
  String get anRange => ar ? 'المدة' : 'Range';
  String get anFlow => ar ? 'الداخل والخارج' : 'Money in and out';
  String get anNet => ar ? 'الصافي' : 'Net';
  String get anSavings => ar ? 'نسبة التوفير' : 'Savings rate';
  String get anOfIncome => ar ? 'من الدخل' : 'of income';

  /// The comparison under the total, against the same length of time just
  /// before it. One month says "last month"; three says "the previous 3
  /// months", because "last month" would be a different comparison.
  /// The comparison when the stretch before this one held nothing: the line
  /// still appears, because a figure with no comparison at all reads as a
  /// screen that forgot to draw it.
  String anNoPrevious(int months) => ar
      ? 'مفيش حاجة في ${months == 1 ? 'الشهر اللي فات' : 'الـ${localizeDigits('$months')} شهور اللي فاتوا'}'
      : 'nothing in the ${months == 1 ? 'previous month' : 'previous $months months'}';

  /// The percentage is measured against the period on screen, not against the
  /// one before it, so the line also names what it is compared with: a reader
  /// who divides the other way round still sees the number it came from.
  String anVsPrevious(String pct, int months, {String? previous}) => ar
      ? '$pct عن ${months == 1 ? 'الشهر اللي فات' : 'الـ${localizeDigits('$months')} شهور اللي فاتوا'}${previous == null ? '' : ' (كان $previous)'}'
      : '$pct vs ${months == 1 ? 'last month' : 'previous $months months'}${previous == null ? '' : ' (was $previous)'}';
  String get anByCategory => ar ? 'فلوسك رايحة فين' : 'Where it goes';
  String get anCompare => ar ? 'شهر بشهر' : 'Month by month';
  String get anTrends => ar ? 'اتجاه التصنيفات' : 'Category trends';
  String get anAvgDay => ar ? 'في اليوم' : 'A day';
  String get anAvgMonth => ar ? 'في الشهر' : 'A month';
  String get anMonthsShort => ar ? 'شهور' : 'months';
  /// Income is not filed under the spending categories: the section says
  /// where the money came from, in the same words and the same rows.
  String get anByCategoryIncome =>
      ar ? 'الدخل جاي من فين' : 'Where the income comes from';
  String get anByAccount => ar ? 'حسب الحساب' : 'By account';
  String get anByAccountIncome =>
      ar ? 'الداخل حسب الحساب' : 'Income by account';
  String get anOfSpend => ar ? 'من المصاريف' : 'of spend';
  String get anTrendsIncome => ar ? 'اتجاه الدخل' : 'Income trends';
  String get anBiggest => ar ? 'أكبر الحركات' : 'Biggest entries';

  /// The way back out of a main category on Analysis. 'الكل' is the web app's
  /// own word for the same control.
  String get allLabel => ar ? 'الكل' : 'All';

  String get anEmpty => ar
      ? 'مفيش حركات في المدة دي. زوّد شوية والرسومات هتتعبى.'
      : 'No entries in this range yet. Add a few and the charts fill in.';
  String get monthWord => ar ? 'الشهر' : 'month';
  String get noChange => ar ? 'زي الشهر اللي فات' : 'Same as last month';

  String rangeLabel(int months) =>
      localizeDigits(months == 1 ? '1 $monthWord' : '$months $anMonthsShort');

  // Home's Insights and Coming up, from the same dictionary (insights,
  // biggest, vsLast, daily, comingUp, nothingDue, dueLabel, dueToday, paid).
  String get insights => ar ? 'ملاحظات' : 'Insights';
  String get biggest => ar ? 'أكبر تصنيف' : 'Biggest category';
  String get vsLast => ar ? 'مقارنة بالشهر اللي فات' : 'vs last month';
  String get lastMonthNote => ar ? 'كان' : 'was';
  String get comingUp => ar ? 'جاي في الطريق' : 'Coming up';
  String get nothingDue => ar
      ? 'مفيش حاجة مستحقة في الأسبوعين الجايين.'
      : 'Nothing due in the next two weeks.';
  String get dueLabel => ar ? 'مستحق' : 'Due';
  String get dueToday => ar ? 'مستحق النهاردة' : 'Due today';
  /// The web's bill list: the two actions on a row that is already paid or
  /// still waiting, and the figure that is neither paid nor due yet.
  String get undoPay => ar ? 'تراجع عن الدفع' : 'Undo payment';
  String get remainingLabel => ar ? 'الباقي' : 'Left to pay';

  String get paid => ar ? 'مدفوع' : 'Paid';
  String get billsTitle =>
      ar ? 'الفواتير والاشتراكات' : 'Bills and subscriptions';
  String get billsHint => ar
      ? 'إنت اللي بتضيفها بنفسك. مفيش حاجة بتتقرأ من بنك.'
      : 'You add these yourself. Nothing is detected from a bank.';
  String get billKind => ar ? 'فاتورة' : 'Bill';
  String get subscription => ar ? 'اشتراك' : 'Subscription';
  String get billsThisMonth => ar ? 'فواتير الشهر' : 'Bills this month';
  String get subsTotal => ar ? 'الاشتراكات في الشهر' : 'Subscriptions a month';
  String get paidCount => ar ? 'مدفوع' : 'paid';
  String get pausedTag => ar ? 'موقوفة' : 'Paused';
  String get skippedTag => ar ? 'متخطية الشهر ده' : 'Skipped this month';
  String get resume => ar ? 'رجّعها' : 'Bring back';

  /// Nothing is preselected any more: an entry saves with a category he can
  /// see, or it does not save.
  String get chooseCategory => ar ? 'اختار تصنيف' : 'Choose a category';
  String get errCategory =>
      ar ? 'اختار تصنيف الأول' : 'Choose a category first';

  String get overdue => ar ? 'متأخرة' : 'Overdue';

  /// The other side of the same fact: the due date has not come yet. A bill in
  /// a period that has begun can still be upcoming, and saying Overdue for it
  /// was wrong.
  String get upcoming => ar ? 'قادمة' : 'Upcoming';
  String get budgetsHint => ar
      ? 'ميزانية كل تصنيف بتفضل شغالة في كل الشهور لحد ما تغيرها.'
      : 'A budget per category carries to every month until you change it.';
  String get noSpendingYet =>
      ar ? 'مفيش مصاريف في الشهر ده لسه.' : 'Nothing spent this month yet.';
  String get noBudget => ar ? 'مفيش ميزانية' : 'No budget';
  String get budgeted => ar ? 'الميزانية' : 'Budgeted';
  String get noLimit => ar ? 'مفيش حد متحدد' : 'No limit set';
  // "زيادة" on its own reads as "an increase"; this says the spending went
  // past the income.
  String get overBy => ar ? 'أكتر من الدخل بـ' : 'Over by';

  /// The two ends of a stepper, for a screen reader.
  String get decrease => ar ? 'أقل' : 'Less';
  String get increase => ar ? 'أكتر' : 'More';

  /// The overrun line when nothing has been recorded as income: there is no
  /// denominator to be a share of, and saying "of 0 income" is nonsense.
  ///
  /// The Arabic says the same two things as the English, in the same order, in
  /// Egyptian Arabic: he has gone past his income by this much, and no income
  /// is recorded this month. "زيادة" alone read as "an increase", and "ومع"
  /// made a sentence that did not parse.
  String overNoIncome(String amount) => localizeDigits(
    ar
        ? 'أكتر من الدخل بـ $amount، ومفيش دخل متسجل الشهر ده'
        : 'Over by $amount with no income recorded this month',
  );

  /// Under an overspent hero: what the overspend is measured against.
  String ofIncome(String income) =>
      localizeDigits(ar ? 'من دخل $income' : 'of $income income');

  /// Under a hero with money left: what is actually left, spread over the days
  /// that are left. Not the average spent so far - that is a different number
  /// and reads as advice.
  String perDayLeft(String amount, int days) => localizeDigits(
    ar
        ? 'حوالي $amount في اليوم لآخر $days يوم'
        : 'about $amount a day for the last $days ${days == 1 ? 'day' : 'days'}',
  );

  /// A spent-per-day figure, named so it cannot be mistaken for a budget.
  String get spentPerDaySoFar =>
      ar ? 'اتصرف في اليوم لحد دلوقتي' : 'Spent a day so far';

  /// Under the balance: what a day of the rest of the cycle can spend, taken
  /// from the balance itself. One figure and no words around it - the days left
  /// are already on the line above, and repeating them is what made the card
  /// read as a paragraph instead of a number.
  String aDayFromBalance(String amount) =>
      localizeDigits(ar ? '≈ $amount في اليوم' : '≈ $amount a day');

  /// The last day of the cycle: there is no average left to take, so the
  /// balance is what today has.
  String leftForToday(String amount) =>
      localizeDigits(ar ? '≈ $amount باقي لليوم' : '≈ $amount left for today');

  /// A balance at or below zero: how far past it the money went.
  ///
  /// Measured against the balance, not against the period's income. The line
  /// that compared spending with income printed "Over by 30.50 of 70 EGP
  /// income" under a balance of +113.37, and he read the contradiction.
  String overBalance(String amount) => localizeDigits(
    ar ? 'أكتر من اللي معاك بـ $amount' : 'Over by $amount',
  );

  /// Under the balance: what a day of the rest of the cycle can spend.
  String daysLeftCycle(String perDay, int days) {
    if (ar) {
      // Arabic counts in three bands: one, two, then the plural for 3 to 10,
      // and the singular again from 11. "7 يوم" is wrong; it is "7 أيام".
      if (days == 1) return 'فاضل في الدورة يوم واحد، $perDay في اليوم';
      if (days == 2) return 'يومين فاضلين في الدورة، $perDay في اليوم';
      final int rest = days % 100;
      final String unit = rest >= 3 && rest <= 10 ? 'أيام' : 'يوم';
      return localizeDigits('$days $unit فاضلة في الدورة، $perDay في اليوم');
    }
    return localizeDigits(
      '$days ${days == 1 ? 'day' : 'days'} left this cycle, $perDay a day of it',
    );
  }

  /// Where he is in his cycle, the way the old card said it.
  /// Days left in the cycle with no per-day figure: there is nothing left to
  /// spread, and a negative daily number is not advice.
  String daysLeftOnly(int days) {
    if (ar) {
      if (days == 1) return 'فاضل في الدورة يوم واحد';
      if (days == 2) return 'فاضلين في الدورة يومين';
      final int rest = days % 100;
      final String unit = rest >= 3 && rest <= 10 ? 'أيام' : 'يوم';
      return localizeDigits('فاضلة في الدورة $days $unit');
    }
    return localizeDigits(
      '$days ${days == 1 ? 'day' : 'days'} left this cycle',
    );
  }

  String dayOfCycle(int day, int total) =>
      localizeDigits(ar ? 'يوم $day من $total' : 'Day $day of $total');
  String get closeToLimit => ar ? 'قربت من الحد' : 'Close to the limit';
  String get atLimit => ar ? 'واصل للحد' : 'Right at the limit';
  String get leftInCat => ar ? 'فاضل' : 'left';
  String get saveBudgets => ar ? 'احفظ الميزانية' : 'Save budgets';
  String get budgetsEmpty => ar
      ? 'مفيش ميزانية لسه. حدد مبلغ لأي تصنيف تبدأ تتابعه.'
      : 'No budgets yet. Set a limit on a category to start following it.';
  String get addBudget => ar ? 'حدد ميزانية' : 'Add a budget';
  String get editBudgets => ar ? 'عدّل' : 'Edit';
  String get budgetSearch => ar ? 'دوّر على تصنيف' : 'Find a category';
  String get addBill => ar ? 'أضف فاتورة' : 'Add bill';
  String get editBill => ar ? 'عدّل الفاتورة' : 'Edit bill';
  String get billName => ar ? 'الاسم' : 'Name';
  String get billNamePlaceholder =>
      ar ? 'إيجار، إنترنت، نتفليكس' : 'Rent, internet, Netflix';
  String get dueDay => ar ? 'يوم الاستحقاق' : 'Due day';
  String get kindLabel => ar ? 'النوع' : 'Kind';
  String get amount => ar ? 'المبلغ' : 'Amount';
  String get account => ar ? 'الحساب' : 'Account';
  String get save => ar ? 'احفظ' : 'Save';
  String get cancel => ar ? 'إلغاء' : 'Cancel';
  String get delete => ar ? 'امسح' : 'Delete';
  String get confirmYes => ar ? 'امسح' : 'Delete';
  String get confirmNo => ar ? 'سيبها' : 'Keep';
  // The bundle has a delete confirm for entries only, so this one is built
  // from its own words for the goal sheet.
  String get confirmDeleteGoal => ar ? 'تمسح الهدف ده؟' : 'Delete this goal?';
  String get confirmDeleteBill =>
      ar ? 'تمسح الفاتورة دي؟' : 'Delete this bill?';
  String get keep => ar ? 'سيبها' : 'Keep';
  String get errName => ar ? 'اكتب اسم الفاتورة.' : 'Give the bill a name.';
  String get errDueDay => ar
      ? 'يوم الاستحقاق لازم يكون من 1 لـ 31'
      : 'The due day has to be between 1 and 31';
  String get errAmount => ar ? 'اكتب مبلغ صحيح.' : 'Enter an amount.';
  String get noBills => ar
      ? 'لسه مفيش فواتير. ضيف الإيجار أو الإنترنت أو اشتراك عشان تشوف اللي جاي.'
      : 'No bills yet. Add rent, internet or a subscription to see what is coming.';

  String get addEntry => ar ? 'أضف حركة' : 'Add entry';
  /// The eye in the header. It says what the tap will do, not what the state
  /// is: "hide the figures" while they are showing.
  String get hideFigures => ar ? 'اخفي الأرقام' : 'Hide figures';
  String get showFigures => ar ? 'إظهار الأرقام' : 'Show figures';

  String get addTitle => ar ? 'حركة جديدة' : 'New entry';

  /// What a screen reader says for the round back button, in both languages.
  String get backLabel => ar ? 'رجوع' : 'Back';
  String get heroArtLabel =>
      ar ? 'رسمة Moneyday' : 'Moneyday illustration';

  /// The month arrows on Activity and Home. They moved the period but said
  /// nothing to a screen reader, so they are named for what they do.
  String get prevMonthLabel => ar ? 'الشهر السابق' : 'Previous month';
  String get nextMonthLabel => ar ? 'الشهر اللي بعده' : 'Next month';
  String get editTitle => ar ? 'عدّل الحركة' : 'Edit entry';
  String get transferTitle => ar ? 'تحويل' : 'Transfer';
  String get confirmDeleteEntry =>
      ar ? 'تمسح الحركة دي؟' : 'Delete this entry?';
  String get deletedToast => ar ? 'اتمسحت' : 'Deleted';
  String get deleteAccount => ar ? 'امسح الحساب' : 'Delete account';
  String get autoAllowedNow =>
      ar ? 'قراءة الرسائل اتفتحت' : 'Reading messages is on';
  String get autoNotAllowed => ar
      ? 'القراءة لسه مقفولة. تقدر تفتحها من إعدادات الموبايل.'
      : 'Reading is still off. You can turn it on in the phone settings.';

  /// After a refusal, the only route left is the system settings: Android does
  /// not show the prompt a second time.
  String get autoOpenSettings =>
      ar ? 'افتح إعدادات الموبايل' : 'Open phone settings';

  String get autoWebNoReading => ar
      ? 'قراءة رسائل البنك بتحصل على الموبايل، مش على الويب.'
      : 'Bank messages are read on the phone, not on the web.';
  String get editProfile => ar ? 'عدّل اسمك ورقمك' : 'Edit your name and phone';
  String get changePassword => ar ? 'غيّر كلمة السر' : 'Change password';
  String get resetSent => ar
      ? 'بعتنالك لينك تغيير كلمة السر على إيميلك.'
      : 'A password reset link is on its way to your email.';
  String get newPasswordHint => ar ? 'كلمة السر الجديدة' : 'New password';
  String get passwordChanged => ar ? 'كلمة السر اتغيرت' : 'Password changed';
  String get passwordTooShort => ar
      ? 'كلمة السر لازم 8 حروف على الأقل'
      : 'A password needs at least 8 characters';
  String get signOut => ar ? 'اخرج من الحساب' : 'Sign out';
  String get signOutBody => ar
      ? 'هتخرج من الحساب على الجهاز ده. بياناتك على الحساب زي ما هي، وأول ما تدخل تاني هتتلاقاها.'
      : 'You will sign out on this device. Your data stays on the account and comes back the next time you sign in.';
  String get deleteAccountBody => ar
      ? 'ده بيمسح الحساب وكل اللي فيه، ومش ممكن ترجع بعده. متأكد؟'
      : 'This deletes the account and everything in it, and it cannot be undone. Are you sure?';
  String get selectAll => ar ? 'اختر الكل' : 'Select all';

  /// The row menu's way into selection: it selects the row he held, not the
  /// month. It said "Select all" and selected one, which is a label promising
  /// something the tap does not do.
  String get selectRow => ar ? 'تحديد' : 'Select';
  String selectedCount(int n) =>
      localizeDigits(ar ? '$n متحددين' : '$n selected');
  String get editEntryLabel => ar ? 'عدّل الحركة' : 'Edit entry';
  String deletedMany(int n) => localizeDigits(ar ? 'اتمسحوا $n' : 'Deleted $n');

  /// A delete that did not take every row. The count is what actually went, and
  /// the reason is the account's own sentence about the one that did not.
  String deletedSome(int done, int total, String why) => localizeDigits(
    ar ? 'اتمسح $done من $total. $why' : 'Deleted $done of $total. $why',
  );

  // ------------------------------------------------------------ installments --

  String get installments => ar ? 'التقسيط' : 'Installments';
  String get installmentName => ar ? 'الاسم' : 'Name';
  String get installmentPayments => ar ? 'قسط' : 'payments';
  String get installmentNew => ar ? 'خطة تقسيط جديدة' : 'New installment plan';
  String get installmentTotal => ar ? 'المبلغ الكلي' : 'Total amount';
  String get installmentCount => ar ? 'عدد الأقساط' : 'Number of payments';
  String get installmentFirst => ar ? 'أول قسط' : 'First payment';
  String get installmentPer => ar ? 'القسط' : 'Each payment';
  String get installmentPaidOf => ar ? 'اتدفع' : 'paid';
  String get installmentNext => ar ? 'القسط الجاي' : 'Next payment';
  String get installmentRemaining => ar ? 'الباقي' : 'Left to pay';
  String get installmentDone => ar ? 'الخطة خلصت' : 'Plan finished';
  String get installmentLast => ar ? 'آخر قسط' : 'Last payment';
  String get subInstallments =>
      ar ? 'خطط بتقسطها على شهور' : 'Plans split over months';
  String get installmentNoneYet =>
      ar ? 'لسه مفيش خطط · اعمل خطة' : 'No plans yet · make one';
  String get installmentEmpty => ar
      ? 'مفيش خطط تقسيط لسه. أي حاجة بتقسمها على شهور تتكتب هنا، والتطبيق يقسمها ويحسبلك كل قسط.'
      : 'No installment plans yet. Anything you split over months goes here, and the app works out each payment.';
  String get installmentPlans => ar ? 'خطط' : 'plans';
  String get installmentPaymentsLeft => ar ? 'قسط فاضل' : 'payments left';
  /// The hero's one line. Arabic counts in its own grammar: one, the dual,
  /// then the plural up to ten, then the singular again from eleven - so the
  /// line is written, not assembled from a number and a noun.
  String installmentSummary(int plans, int left) => ar
      ? '${_arCount(plans, 'خطة واحدة', 'خطتين', 'خطط', 'خطة')}'
            ' · '
            '${_arCount(left, 'قسط واحد', 'قسطين', 'أقساط فاضلة', 'قسط فاضل')}'
      : '${formatCount(plans)} plans · ${formatCount(left)} payments left';
  String get installmentNotSaved =>
      ar ? 'الخطة ما اتحفظتش' : 'The plan was not saved';
  /// Paid of the total. Arabic says it in words, because a slash between two
  /// Arabic-Indic numbers flips them round and reads "12 / 3".
  String installmentOf(int paid, int count) => ar
      ? '${localizeDigits('$paid')} من ${localizeDigits('$count')}'
      : '$paid / $count';

  /// The line the confirmation shows before anything is removed. It names the
  /// account and says exactly what goes with it.
  String deleteAccountConfirm(String name, int entries) => localizeDigits(
    ar
        ? 'امسح $name؟ هيتمسح معاه $entries حركة من سجلك، والحساب مش هيرجع.'
        : 'Delete $name? Its $entries ${entries == 1 ? 'entry' : 'entries'} go with it, and the account cannot be brought back.',
  );
  String get typeLabel => ar ? 'النوع' : 'Type';
  String get category => ar ? 'التصنيف' : 'Category';
  String get fromAccount => ar ? 'من' : 'From';
  String get toAccount => ar ? 'إلى' : 'To';
  String get dateLabel => ar ? 'التاريخ' : 'Date';
  String get merchantLabel => ar ? 'المحل / المكان' : 'Merchant';
  String get merchantHint =>
      ar ? 'اسم المحل أو المكان' : 'Store or merchant name';
  String get descriptionLabel => ar ? 'الوصف' : 'Note';
  String get descriptionHint => ar ? 'ده كان لإيه؟' : 'What was this for?';
  // He rejected the Arabized English ("تاجات"); the Arabic word is وسوم, the
  // same rule that turned "Automation" into "التسجيل التلقائي".
  String get tagsLabel => ar ? 'وسوم' : 'Tags';
  // Reading a receipt: the read is offered, never taken, and what it found is
  // shown before anything is written into the entry.
  String get receiptRead => ar ? 'اقرا إيصال' : 'Read a receipt';
  String get receiptReading => ar ? 'بيقرا الإيصال…' : 'Reading the receipt…';
  String get receiptUse => ar ? 'استخدم الأرقام' : 'Use these numbers';
  String get receiptDismiss => ar ? 'سيبها' : 'Leave it';
  String receiptLeft(int n) =>
      localizeDigits(ar ? 'فاضل النهارده: $n' : '$n left today');
  String get receiptNoSession => ar
      ? 'قراءة الإيصال محتاجة تكون مسجل دخول.'
      : 'Reading a receipt needs a signed-in account.';
  String get receiptCapped => ar
      ? 'خلصت قراءات النهارده (٤٠). جرّب تاني بكره.'
      : 'Today\'s 40 reads are used up. Try again tomorrow.';
  String get receiptAiQuota => ar
      ? 'حصة الـ AI اللي في حسابك خلصت.'
      : 'Your account\'s AI quota is spent.';
  String get receiptUnreadable => ar
      ? 'مقدرتش أقرا إيصال في الصورة دي.'
      : 'I could not read a receipt in that picture.';
  String get receiptUnavailable => ar
      ? 'الخدمة مش متاحة دلوقتي. جرّب تاني بعد شوية.'
      : 'The service is not reachable right now. Try again in a bit.';
  String get receiptConfidence => ar ? 'الثقة' : 'Confidence';

  /// The reader's own word for how sure it is, said in the interface's
  /// language. An unknown word is passed through rather than swallowed: the
  /// route may add one, and a blank would say the read said nothing.
  String receiptConfidenceWord(String word) {
    switch (word.toLowerCase()) {
      case 'high':
        return ar ? 'عالية' : 'High';
      case 'medium':
        return ar ? 'متوسطة' : 'Medium';
      case 'low':
        return ar ? 'ضعيفة' : 'Low';
      default:
        return word;
    }
  }

  String get receiptTotal => ar ? 'الإجمالي' : 'Total';
  String get entryPhotoLabel => ar ? 'صورة' : 'Picture';
  String get entryPhotoAdd => ar ? 'ضيف صورة' : 'Add a picture';
  String get entryPhotoChange => ar ? 'غيّر' : 'Change';
  String get entryPhotoRemove => ar ? 'شيل' : 'Remove';

  /// The picture opened over the page: what the two buttons say, and what
  /// happens when the phone takes it or refuses it.
  String get photoViewTitle => ar ? 'الصورة' : 'Picture';
  String get photoSaved => ar ? 'اتحفظت في صور الجهاز' : 'Saved to your pictures';
  String get photoSaveFailed =>
      ar ? 'مقدرتش أحفظها على الجهاز' : 'Could not save it to the device';
  String get tagHint => ar ? 'ضيف وسوم' : 'Add a tag';

  // One subtitle per tab, under the tab's own name in the header. Each one is
  // short enough to fit the header on one line at his phone's width: the
  // longer wording was cut off with an ellipsis ("Bills and subscriptions you
  // add…"), which reads as a broken screen rather than a subtitle.
  String get subBills =>
      ar ? 'فواتير واشتراكات' : 'Bills and subscriptions';
  // Short enough to fit the header on one line at his phone's width: the
  // longer sentence was cut off mid-word ("Limits you set for each c...").
  String get subBudgets => ar ? 'حدود لكل تصنيف.' : 'Limits per category.';
  String get subAccounts =>
      ar ? 'كل حساب فيه كام.' : 'What each account holds.';

  // Settings. The two lines the web app wrote about a browser copy and an
  // account sync are rewritten to what is true: this device, and nothing else.
  String get optionsTitle => ar ? 'الإعدادات' : 'Settings';
  String get appearanceLabel => ar ? 'المظهر' : 'Appearance';

  /// Above the accent swatches: says what the row does, not what it is called.
  String get accentLabel => ar ? 'لون التطبيق' : 'Accent colour';

  /// The account panel once a session exists: what it reads and what it does
  /// not do.
  /// What Settings says about the session. It used to promise the app wrote
  /// nothing, which stopped being true the day saving to the account landed -
  /// and it is what made him ask whether the app saves at all.
  String get accountReadOnly => ar
      ? 'متوصل. بيقرا من حسابك وبيحفظ فيه.'
      : 'Connected. Reading from your account and saving to it.';
  String get accountUnverified => ar
      ? 'متوصل، بس الإيميل لسه مش متأكد.'
      : 'Connected, but the email is not verified yet.';

  /// Says what it does: reads his data from the account again.
  String get reloadLabel => ar
      ? 'اقرا بياناتي من الحساب تاني'
      : 'Read my data from the account again';

  /// The session outlived its token: the person is still on this phone, and one
  /// sign-in puts the account back in sync.
  String get signInAgain => ar ? 'سجّل دخول تاني' : 'Sign in again';
  String get signInAgainBody => ar
      ? 'جلستك لسه على التليفون، بس محتاجة تسجيل دخول تاني عشان تتزامن مع الحساب.'
      : 'Your session is still on this phone, but it needs one sign-in to sync with the account.';

  /// The dialog that follows a CSV save. It says saved only after the file is
  /// actually on the device; a browser hand-off says so instead.
  // The backup: one file the app made and reads back. It is not a spreadsheet
  // and the copy says so, because an import screen that looks like a CSV one is
  // how someone loads the wrong file.
  // The reports: they leave and change nothing. The copy says so once, above
  // them, rather than on each row.
  String get reportsLabel => ar ? 'التقارير' : 'Reports';
  String get reportsNote => ar
      ? 'التقرير بيطلع ومش بيغيّر أي حاجة في حسابك.'
      : 'A report goes out and changes nothing in your account.';
  /// The header's export control on the web, where the two reports are one
  /// button and a choice of format.
  String get reportExport => ar ? 'تصدير' : 'Export';

  String get reportExcel => ar ? 'تقرير Excel' : 'Excel report';
  String get reportExcelBody => ar
      ? 'ملف واحد، ست شيتات: الحركات، الملخص، الحسابات، التصنيفات، الميزانيات، الفواتير.'
      : 'One file, six sheets: transactions, summary, accounts, categories, budgets, bills.';
  String get reportPdf => ar ? 'تقرير PDF' : 'PDF report';
  String get reportPdfBody => ar
      ? 'ثلاث صفحات: الملخص ووين راحت الفلوس، وبعدين الحركات والحسابات، وبعدين التصنيفات.'
      : 'Three pages: the summary and where it went, then the entries and accounts, then the categories.';
  String get backupTitle => ar ? 'النسخة الاحتياطية' : 'Backup';
  String get backupBody => ar
      ? 'ملف واحد فيه كل حاجة: الحسابات بأرصدتها وحدودها، وكل الحركات، والتصنيفات والميزانيات والفواتير والأهداف والإعدادات. الاسترجاع بيرجّع الدفتر كله زي ما كان.'
      : 'One file with everything: the accounts with their balances and limits, every movement, the categories, budgets, bills, goals and settings. Restoring puts the whole ledger back as it was.';
  String get backupExport => ar ? 'صدّر نسخة' : 'Export a backup';
  String get backupRestore => ar ? 'استرجع من ملف' : 'Restore from a file';
  String backupPickFailed(String why) => localizeDigits(
    ar ? 'مقدرتش أقرا الملف: $why' : 'Could not read that file: $why',
  );
  String get backupNotOne => ar
      ? 'الملف ده مش نسخة احتياطية من موني داي.'
      : 'That file is not a Moneyday backup.';
  String get backupBroken => ar
      ? 'الملف ناقص أو بايظ، مش هرجّعه نصّه.'
      : 'That backup is damaged. It will not be half-restored.';
  String backupFromNewer(String version) => localizeDigits(
    ar
        ? 'النسخة دي من إصدار أحدث ($version). حدّث التطبيق الأول.'
        : 'This backup was written by a newer version ($version). Update the app first.',
  );
  String get backupRestoreTitle =>
      ar ? 'استرجاع النسخة' : 'Restore this backup';
  String backupRestoreBody(String filename) => localizeDigits(
    ar
        ? 'هيستبدل كل اللي في التطبيق دلوقتي باللي في $filename. مش هيضيف فوقهم.'
        : 'This replaces everything in the app with what is in $filename. It does not add to it.',
  );

  /// What the file holds, in figures: the number of accounts and of entries.
  /// A restore asks for a decision, so it says the size of what it replaces.
  String backupContents(int accounts, int entries) => localizeDigits(
    ar
        ? '$accounts حساب · $entries حركة'
        : '$accounts accounts · $entries entries',
  );

  /// The promise the backup file makes, in one line, beside the export.
  String get backupHolds => ar
      ? 'الحسابات بأنواعها وعملاتها وأرصدتها الافتتاحية وحدودها، وكل حركة، والتصنيفات والميزانيات والفواتير والأهداف والإعدادات.'
      : 'The accounts with their kinds, currencies, opening balances and limits, every entry, and the categories, budgets, bills, goals and settings.';
  String get backupRestoreGo => ar ? 'استرجع' : 'Restore';
  String get backupRestored =>
      ar ? 'الدفتر رجع زي ما كان.' : 'The ledger is back.';
  String get backupNote => ar
      ? 'الملف بياني ومقروء، وممكن تفتحه أو تحتفظ بيه بره التطبيق.'
      : 'The file is plain and readable: you can open it, or keep it outside the app.';
  String get backupSavedTitle => ar ? 'النسخة اتحفظت' : 'Backup saved';
  String get backupHandedTitle =>
      ar ? 'النسخة اتنزّلت' : 'Backup handed to the browser';
  String get backupCouldNotSave =>
      ar ? 'مقدرتش أحفظ الملف' : 'Could not save the file';
  String get backupFailedBody => ar
      ? 'مفيش ملف اتكتب، فالنسخة لسه مش موجودة بره التطبيق.'
      : 'No file was written, so the backup is not outside the app yet.';
  String get backupNotShared => ar ? 'المشاركة اتلغت' : 'Not shared';
  String get backupUnavailable => ar ? 'مقدرتش' : 'Could not';
  String get csvSavedTitle => ar ? 'الملف اتحفظ' : 'File saved';
  String get csvHandedTitle =>
      ar ? 'الملف نزل في المتصفح' : 'File handed to your browser';
  String get csvCouldNotSave =>
      ar ? 'مقدرتش أحفظ الملف' : 'Could not save the file';
  String get csvSavedBody => ar
      ? 'تقدر تبعته أو تفتحه من هنا.'
      : 'You can share it or open it from here.';
  String get csvFailedBody => ar
      ? 'المساحة على الجهاز مش كفاية أو الملف مقفول.'
      : 'The device storage refused the file.';
  String get shareLabel => ar ? 'شارك' : 'Share';
  String get openFileLabel => ar ? 'افتح الملف' : 'Open file';
  String get csvShared => ar ? 'اتشارك' : 'Shared';
  String get csvNotShared => ar ? 'مشاركة اتلغت' : 'Not shared';
  String get csvUnavailable => ar ? 'مقدرتش' : 'Could not';

  // ---- Reminders ----
  String get remindersLabel => ar ? 'التنبيهات' : 'Reminders';
  String get remindersOn => ar ? 'التنبيهات شغالة' : 'Reminders are on';
  String get remindersOff => ar ? 'التنبيهات مقفولة' : 'Reminders are off';
  String get remindersOffBody => ar
      ? 'من غير إذن التنبيهات مش هقدر أفكّرك.'
      : 'Without permission I cannot remind you.';
  String get remindersEnable => ar ? 'شغّلها' : 'Turn on';

  /// Shown once Android has stopped asking: the button opens the system page
  /// instead, because asking again would do nothing.
  String get remindersBlocked => ar
      ? 'الموبايل مش هيسأل تاني. افتح إعدادات التنبيهات وفكها من هناك.'
      : 'Android will not ask again. Allow notifications in the phone settings.';
  String get remindersOpenSettings => ar ? 'افتح الإعدادات' : 'Open settings';

  /// Said right after he saves a bill, so a reminder he just set cannot sit
  /// silent because of a permission he never saw.
  String get notifOffTitle => ar ? 'الإشعارات مقفولة' : 'Notifications are off';
  String billNotifOffBody(int day) => localizeDigits(
    ar
        ? 'الفاتورة دي هتفكرك الساعة 9 الصبح يوم $day. بس الإشعارات مقفولة على التليفون، فمش هيوصلك حاجة لحد ما تسمح بيها.'
        : 'This bill will remind you at 9:00 on day $day. Notifications are off on this phone, so nothing will arrive until you allow them.',
  );
  String get notifAllow => ar ? 'اسمح بالإشعارات' : 'Allow notifications';
  String get notifLater => ar ? 'مش دلوقتي' : 'Not now';
  String get billNotifOnBody => ar
      ? 'هتفكرك الساعة 9 الصبح يوم الاستحقاق.'
      : 'It will remind you at 9:00 on the day it is due.';
  String get remindersRearm => ar ? 'ظبّطها تاني' : 'Re-arm';
  String remindersNext(String when) =>
      localizeDigits(ar ? 'الجاي $when' : 'Next $when');
  String get remindersToastOn => ar ? 'التنبيهات اتظبطت' : 'Reminders are set';
  String get remindersToastOff => ar
      ? 'مفيش إذن تنبيهات، افتحها من إعدادات الموبايل.'
      : 'No notification permission. Turn it on in the phone settings.';

  // ---- Phone side of automation ----
  String get smsLabel => ar ? 'قراءة الرسايل' : 'Message reading';
  String get smsGranted => ar ? 'الإذن متاح' : 'Permission granted';

  /// The title when the permission is there but the phone may still stop the
  /// reader. It never says granted on its own while the second half is untrue.
  String get smsGrantedNotExempt => ar
      ? 'الإذن متاح · الخلفية مش مضمونة'
      : 'Permission granted · background not guaranteed';
  /// The phone's own reason for not starting the reader, printed rather than
  /// smoothed over: it is the one sentence that can be acted on.
  String get accountInstapayFee =>
      ar ? 'ضيف فيز إنستا باي' : 'Add the InstaPay fee';
  String get accountInstapayFeeHint => ar
      ? 'شغّله لو البنك مش بيكتب الفيز في الرسالة. لو بيكتبه (زي HSBC) سيبه مقفول.'
      : 'Turn it on when the bank leaves the fee out of its message. Leave it off when it prints it (HSBC does).';

  String smsServiceRefused(String why) =>
      ar ? 'النظام رفض تشغيل القارئ: $why' : 'The phone refused to start the reader: $why';
  String get smsVendorSettings => ar
      ? 'افتح إعدادات الشركة (بدء تلقائي)'
      : 'Open the maker\'s autostart screen';
  String get smsDenied =>
      ar ? 'مفيش إذن لقراءة الرسايل' : 'No permission to read messages';
  String get smsDeniedBody => ar
      ? 'من غير الإذن مش هقدر أقرا رسايل البنك.'
      : 'Without it I cannot read bank messages.';
  String get smsEnable => ar ? 'اسمح' : 'Allow';
  String get smsReading => ar ? 'بيقرا...' : 'Reading...';
  String get smsNever => ar ? 'لسه مقرتش' : 'Not checked yet';

  /// The truth about when the phone is read. There is no background reader, so
  /// the page says so rather than letting a switch on a screen imply one.
  /// The reader is armed and the phone will leave it alone.
  /// The read that proves the reader works: written while the app was closed.
  String smsLastBackground(String when, int count) => localizeDigits(
    ar
        ? 'آخر قراية والتطبيق مقفول: $when · $count'
        : 'Last read with the app closed: $when · $count',
  );

  String get smsNoBackgroundYet => ar
      ? 'لسه مفيش قراية والتطبيق مقفول.'
      : 'Nothing read with the app closed yet.';

  /// The catch-up, labelled as what it is: messages written when he opened the
  /// app, which proves the queue was drained and NOT that the reader works.
  String smsCaughtUp(String when, int count) => localizeDigits(
    ar
        ? 'لما فتحت التطبيق اتقروا: $count ($when)'
        : 'Caught up when you opened the app: $count ($when)',
  );

  String get smsReaderOn =>
      ar ? 'القراءة شغالة في الخلفية.' : 'Reading runs in the background.';

  /// Armed, but the phone may kill it. Said plainly, with the reason, so a
  /// silent stop is never mistaken for a reader that is working.
  String get smsReaderLimited => ar
      ? 'القراءة شغالة، بس الموبايل ممكن يقفلها عشان توفير البطارية. اسمح للتطبيق يشتغل في الخلفية عشان تفضل شغالة.'
      : 'Reading is on, but the phone may stop it to save battery. Allow the app to run in the background so it keeps working.';

  /// The reason, in plain words, before the phone's own dialog appears.
  String get smsBatteryWhy => ar
      ? 'عشان نقرا رسايل البنك والتطبيق مقفول، لازم الموبايل ما يقفلش التطبيق. من غير كده القراءة بتقف من غير ما تعرف.'
      : 'To read bank messages while the app is closed, the phone has to stop closing it. Without that, reading stops and you are not told.';

  String get smsBatteryAllow =>
      ar ? 'اسمح بالشغل في الخلفية' : 'Allow background running';

  /// What the phone has handed the app, ever. The line that separates "the
  /// message never reached us" from "it reached us and could not be written".
  String smsReceiverLine(DateTime? at, int count) {
    if (count == 0) {
      return ar
          ? 'التليفون ما سلّمش ولا رسالة للتطبيق من يوم ما اتركّب.'
          : 'The phone has never handed a message to the app since it was installed.';
    }
    final String when = at == null
        ? ''
        : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return localizeDigits(
      ar
          ? 'التليفون سلّم $count رسالة، آخرها $when.'
          : 'The phone handed over $count messages, the last at $when.',
    );
  }

  /// The last background write attempt, in its own words: how many messages
  /// were waiting, how many became rows, whether there was a session to write
  /// with, and the failure's own sentence when there was one.
  String smsWriteLine(
    String when,
    int queued,
    int wrote,
    bool session,
    String error,
  ) {
    if (ar) {
      final String head =
          'آخر محاولة كتابة $when: في الطابور $queued، اتسجل $wrote';
      final String ses = session ? '' : '، بدون جلسة';
      return error.isEmpty
          ? localizeDigits('$head$ses')
          : localizeDigits('$head$ses — $error');
    }
    final String head =
        'Last write $when: $queued waiting, $wrote recorded';
    final String ses = session ? '' : ', no session';
    return error.isEmpty ? '$head$ses' : '$head$ses — $error';
  }

  String get smsNoReceive => ar
      ? 'استقبال الرسايل الجديدة مقفول: التليفون مش هيسلّم الرسالة وهي واصلة.'
      : 'Receiving a new message is off: the phone will not hand one over as it arrives.';

  String get smsReadsWhenOpen => ar
      ? 'بيقرأ الرسايل الجديدة كل مرة ترجع للتطبيق. مفيش قراءة والتطبيق مقفول.'
      : 'New messages are read each time you come back to the app. Nothing is read while it is closed.';
  String smsLastCheck(String when) =>
      localizeDigits(ar ? 'آخر قراءة $when' : 'Last check $when');

  /// What a scan looked at, and why it kept what it kept. A zero on its own
  /// tells him nothing; these are the numbers he can read back to us.
  /// The read, as one sentence whose numbers add up.
  ///
  /// Every figure here is part of the same set: what the phone walked, how many
  /// of those were codes it dropped, how many were kept with a money figure and
  /// how many without, and - only when it is not zero - how many the phone did
  /// not hand over. The old line called the kept messages "messages with
  /// amounts" and then counted the ones without an amount inside that same
  /// number, so the three figures added up to more messages than were read.
  String smsScanLine(
    int walked,
    int codes,
    int withAmount,
    int noAmount,
    int unreturned,
  ) {
    if (ar) {
      final String base =
          'بص على $walked رسالة: $withAmount فيها مبلغ، $noAmount من غير مبلغ، واتخطى $codes كود.';
      return unreturned > 0 ? '$base و$unreturned ما وصلوش من التليفون.' : base;
    }
    final String base =
        'Looked at $walked messages: $withAmount had an amount, $noAmount had none, $codes were codes.';
    return unreturned > 0
        ? '$base $unreturned never came back from the phone.'
        : base;
  }

  String smsSkipped(int codes, int noAmount) => localizeDigits(
    ar
        ? 'اتخطى $codes كود، و$noAmount من غير مبلغ'
        : 'Skipped $codes codes, $noAmount with no amount',
  );
  String get smsNoPermissionAtRead => ar
      ? 'القراية نفسها بتقول إن مفيش صلاحية، مع إن الشاشة بتقول ممنوحة.'
      : 'The read itself reports no permission, even though the screen shows it granted.';
  String get smsNothingAtAll => ar
      ? 'التليفون رجّع ولا رسالة. يا مفيش رسايل على الجهاز، يا القراية نفسها مش واصلة للرسايل.'
      : 'The phone returned no messages at all. Either the device holds none, or the read never reached them.';

  String smsCount(int n) {
    if (ar) {
      if (n == 0) return 'مفيش رسايل جديدة';
      if (n == 1) return 'قرأت رسالة واحدة';
      if (n == 2) return 'قرأت رسالتين';
      if (n >= 3 && n <= 10) return 'قرأت $n رسايل';
      return localizeDigits('قرأت $n رسالة');
    }
    return localizeDigits(n == 1 ? 'Read 1 message' : 'Read $n messages');
  }

  // ---- Automation ----
  String get autoTitle => ar ? 'التسجيل التلقائي' : 'Automation';
  // The subject of this card is the screen's own title, التسجيل التلقائي, which
  // is masculine, so every line on the card agrees with it: شغال، بيقرا،
  // بيسجل. Mixing genders inside one card is what he caught.
  String get autoRunning => ar ? 'شغال' : 'Running';
  String get autoPaused => ar ? 'موقوف' : 'Paused';
  // Says what it is doing, not what it would do if it could: it reads. Whether
  // anything is written is answered by the line under it.
  String get autoRunningSub =>
      ar ? 'بيقرا رسايل البنك' : 'Reading bank messages';
  String get autoPausedSub =>
      ar ? 'مش بيقرا حاجة دلوقتي' : 'Not reading anything right now';
  String get autoStop => ar ? 'وقّفه' : 'Stop';
  String get autoStart => ar ? 'شغّله' : 'Start';
  // Without the permission there is nothing to run, so the card says so
  // instead of claiming it is running.
  String get autoNeedsPermission => ar ? 'محتاج إذن' : 'Needs permission';
  String get autoNeedsPermissionSub => ar
      ? 'مش بيقرا رسايل البنك من غير إذنك.'
      : 'It cannot read bank messages without your permission.';
  String get autoTeach => ar ? 'علّمها' : 'Teach';
  String get autoTeachToast => ar ? 'اتعلمت واتسجلت' : 'Taught, and written';
  /// The queue's own heading. It sits above "nothing waiting" so that line is
  /// about messages the reader could not finish, never about the whole page.
  String get autoQueueLabel => ar
      ? 'رسايل محتاجة منك'
      : 'Messages that need you';

  String get autoQueueEmpty => ar
      ? 'مفيش رسالة محتاجة منك'
      : 'No message needs you';
  String get autoNothingYet => ar ? 'لسه مكتبتش حاجة' : 'Nothing written yet';
  String get autoWroteTitle => ar ? 'كتبتها لوحدها' : 'Written automatically';
  String get autoImportTitle =>
      ar ? 'استيراد رسايل قديمة' : 'Import old messages';
  String get autoImportSub =>
      ar ? 'من المرسلين اللي تختارهم' : 'From the senders you pick';
  String get autoImportAction => ar ? 'استورد' : 'Import';

  /// What the last press of Import read, and how much of it can be added.
  String importReadLine(int read, int found) {
    if (ar) {
      final String r = read == 1
          ? 'رسالة واحدة'
          : read == 2
          ? 'رسالتين'
          : (read >= 3 && read <= 10 ? '$read رسايل' : '$read رسالة');
      final String f = found == 1
          ? 'واحدة تتضاف'
          : found == 2
          ? 'اتنين يتضافوا'
          : (found >= 3 && found <= 10 ? '$found يتضافوا' : '$found تتضاف');
      return localizeDigits('قريت $r · $f');
    }
    return localizeDigits(
      'Read $read ${read == 1 ? 'message' : 'messages'} · $found to add',
    );
  }

  /// A press that found nothing new says so, rather than looking dead.
  String importNothingNew(int read) => ar
      ? (read == 0 ? 'مفيش رسايل اتقريت' : 'مفيش جديد في اللي قريته')
      : (read == 0 ? 'No messages were read' : 'Nothing new in what I read');

  /// An account he has not used yet: said plainly, never as a zero.
  /// An account holding nothing: said plainly, never as a zero. One treatment
  /// for both cases - no entries at all, and entries that cancel out - because
  /// two labels for two empty accounts read as two different states.
  String get noBalanceYet => ar ? 'لسه مفيهوش حاجة' : 'Nothing in it yet';
  String get nothingInItYet => noBalanceYet;
  String get balancesTitle => ar ? 'أرصدة الحسابات' : 'Account balances';

  /// The bar splits the accounts that hold money; one that holds none is a
  /// line, not a slice, and the line says why it is not in the bar.
  String get insightNoBalanceShare => ar
      ? 'الحسابات اللي لسه مفيش فيها فلوس مش في الدايرة'
      : 'Accounts with no money yet are not in the pie';

  /// Insights that say something he cannot already see.
  String get insightBudgetLeft => ar ? 'فاضل من الميزانية' : 'Budget left';
  String insightDaysLeft(int n) {
    if (ar) {
      if (n == 0) return 'خلصت الأيام';
      if (n == 1) return 'يوم واحد فاضل';
      if (n == 2) return 'يومين فاضلين';
      if (n >= 3 && n <= 10) return '$n أيام فاضلة';
      return localizeDigits('$n يوم فاضل');
    }
    if (n == 0) return 'No days left';
    return localizeDigits(n == 1 ? '1 day left' : '$n days left');
  }

  String get insightBiggest => ar ? 'أكبر مصاريف' : 'Biggest payments';
  /// The runway card: the one line that answers "will this last".
  String insightRunOut(String day) =>
      ar ? 'هتخلص $day' : 'Runs out $day';
  String insightLastsUntil(String day) =>
      ar ? 'هتكفي لحد $day' : 'Lasts until $day';

  /// "5 days short" - the number that says how much of the cycle is uncovered.
  String insightDaysShort(int n) {
    if (!ar) return n == 1 ? '1 day short' : '$n days short';
    if (n == 1) return 'يوم واحد ناقص';
    if (n == 2) return 'يومين ناقصين';
    if (n <= 10) return '$n أيام ناقصة';
    return '$n يوم ناقص';
  }

  /// The gentler line for a day or two before the end.
  String insightDaysBeforeEnd(int n) {
    if (!ar) {
      return n == 1
          ? '1 day before the cycle ends'
          : '$n days before the cycle ends';
    }
    if (n == 1) return 'يوم قبل آخر الدورة';
    if (n == 2) return 'يومين قبل آخر الدورة';
    if (n <= 10) return '$n أيام قبل آخر الدورة';
    return '$n يوم قبل آخر الدورة';
  }

  String insightCanSpend(String amount) =>
      ar ? 'تقدر تصرف $amount في اليوم' : 'You can spend $amount a day';

  /// What the forecast was measured on, so the number can be taken apart.
  String insightRateLine(String rate, int days) => ar
      ? '$rate في اليوم · من ${formatCount(days)} أيام فيها مصاريف'
      : '$rate a day · from $days days of spending';

  /// The bucket a row lands in when the document gives it no category. A row
  /// is never dropped for being unnamed.
  String get uncategorised => ar ? 'من غير تصنيف' : 'Uncategorised';

  String get insightNoComparison => ar
      ? 'مفيش صرف الشهر اللي فات للمقارنة'
      : 'Nothing last month to compare with';

  /// When the screen last matched the account, said plainly.
  String syncedAt(DateTime? at) {
    if (at == null) return ar ? 'لسه متزامنش' : 'Not synced yet';
    final String hm =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return localizeDigits(ar ? 'متزامن · $hm' : 'Synced · $hm');
  }

  String get autoImportToast =>
      ar ? 'الاستيراد لسه مش موصول' : 'Import is not wired yet';

  String autoQueueTitle(int n) {
    if (ar) {
      if (n == 1) return 'رسالة محتاجة تتعلم';
      if (n == 2) return 'رسالتين محتاجين تتعلموا';
      if (n >= 3 && n <= 10) return '$n رسايل محتاجة تتعلم';
      return localizeDigits('$n رسالة محتاجة تتعلم');
    }
    return localizeDigits(
      n == 1 ? '1 message to teach' : '$n messages to teach',
    );
  }

  /// The read failed, and this is what the phone said. No guessing at a cause.
  String smsReadFailed(String why) => localizeDigits(
    ar ? 'آخر قراءة فشلت: $why' : 'The last read failed: $why',
  );
  String get smsOpenSettings =>
      ar ? 'افتح إعدادات التطبيق' : 'Open app settings';

  /// Adding a bank that is not on the short list: a name he types himself.
  // ---- Bringing a CSV back in ----
  String get csvImportTitle => ar ? 'استيراد CSV' : 'Import a CSV';
  String get csvImportHint => ar
      ? 'الصق نفس الـ CSV اللي التطبيق بيطلعه، أو اللي من الويب. الصفوف اللي موجودة بتتخطى، فالاستيراد مرتين مش بيضاعف حاجة.'
      : 'Paste the same CSV the app exports, or the one from the web app. Rows already here are skipped, so importing twice is safe.';
  String get csvPickFile => ar ? 'اختار ملف CSV' : 'Choose a CSV file';
  String get csvOrPaste =>
      ar ? 'أو الصق محتوى الملف هنا' : "Or paste the file's contents here";
  String csvPickFailed(String why) => localizeDigits(
    ar ? 'الملف ماتقراش: $why' : 'That file could not be read: $why',
  );
  String get csvImportRead => ar ? 'اقرا الملف' : 'Read the file';
  String csvImportFound(int ok, int dup, int err) {
    if (ar) {
      return localizeDigits('يتضاف $ok · موجود قبل كده $dup · مش مفهوم $err');
    }
    return localizeDigits(
      '$ok to add · $dup already here · $err not understood',
    );
  }

  String csvImportAdd(int n) {
    if (ar) {
      if (n == 1) return 'ضيف حركة';
      if (n == 2) return 'ضيف حركتين';
      if (n <= 10) return 'ضيف $n حركات';
      return localizeDigits('ضيف $n حركة');
    }
    return localizeDigits(n == 1 ? 'Add 1 entry' : 'Add $n entries');
  }

  String get csvImportNothing => ar ? 'مفيش حاجة تتضاف' : 'Nothing to add';
  String csvImportDone(int n) => localizeDigits(ar ? 'اتضاف $n' : '$n added');

  /// How many more messages from the same sender are waiting behind the one
  /// shown, so a long list reads as a few decisions.
  String autoMoreWaiting(int n) =>
      localizeDigits(ar ? 'و$n كمان' : (n == 1 ? 'and 1 more' : 'and $n more'));

  String get autoIgnore => ar ? 'تجاهل' : 'Ignore';
  String autoIgnored(int n) => localizeDigits(
    ar
        ? 'اتشال $n رسالة من المرسل ده، ومش هيقرا منه تاني'
        : (n == 1
              ? 'Ignored that sender and dropped 1 message'
              : 'Ignored that sender and dropped $n messages'),
  );

  String get autoWhichBank => ar ? 'البنك' : 'Which bank';
  String get autoWhichAccount => ar ? 'الحساب' : 'Which account';
  String get autoMoneyOut => ar ? 'مصروف' : 'Money out';
  String get autoMoneyIn => ar ? 'دخل' : 'Money in';
  String get autoNoAmountShort => ar ? 'من غير مبلغ' : 'no amount';

  String get walletsLabel => ar ? 'محافظ' : 'Wallets';
  String get banksLabel => ar ? 'بنوك' : 'Banks';
  String get bankAnyName => ar ? 'اسم أي بنك' : 'Any bank by name';
  String get bankAdd => ar ? 'ضيف' : 'Add';
  String bankAdded(String name) =>
      localizeDigits(ar ? 'اتضاف $name' : '$name added');
  String get bankAlreadyThere =>
      ar ? 'البنك ده موجود بالفعل' : 'That bank is already there';

  // ---- The one time the app asks for notifications itself ----
  String get remindAskTitle =>
      ar ? 'خلّي موني داي يذكّرك' : 'Let Moneyday remind you';
  String get remindAskBody => ar
      ? 'الإشعارات مقفولة. من غيرها مفيش تذكير بالصرف كل شوية، ومفيش تنبيه بفاتورة يوم ما تحل.'
      : 'Notifications are off. Without them there is no nudge to log spending, and no bill notice on the day it is due.';
  String get remindAllow => ar ? 'اسمح بالإشعارات' : 'Allow notifications';
  String get remindNotNow => ar ? 'مش دلوقتي' : 'Not now';

  // ---- Importing old messages ----
  String get importTitle => ar ? 'استيراد رسايل قديمة' : 'Import old messages';
  String get importPeriod => ar ? 'من إمتى؟' : 'From when?';
  String get importSenders => ar ? 'مين المرسلين؟' : 'Which senders?';
  String get importRangeAll => ar ? 'من الأول خالص' : 'From the beginning';
  String get importRangeWeek => ar ? 'آخر أسبوع' : 'Last week';
  String get importRangeMonth => ar ? 'آخر شهر' : 'Last month';
  String get importRangeQuarter => ar ? 'آخر 3 شهور' : 'Last 3 months';
  String get importRangeYear => ar ? 'آخر سنة' : 'Last year';
  String get importAllSenders => ar ? 'كل المرسلين' : 'All senders';
  String get autoNoSenderYet => ar ? 'لسه مفيش مرسل' : 'No sender yet';
  String get autoLinkSender => ar ? 'اربطه' : 'Link';
  String get importNext => ar ? 'التالي' : 'Next';
  String get importRun => ar ? 'استورد' : 'Import';
  String get importNothingRead => ar
      ? 'مفيش رسايل اتقرت. الاستيراد محتاج إذن قراءة الرسايل الأول.'
      : 'Nothing was read. Import needs permission to read messages first.';
  String importSummary(String range, int n) {
    if (ar) {
      final String c = n == 1
          ? 'مرسل واحد'
          : n == 2
          ? 'مرسلين'
          : (n >= 3 && n <= 10)
          ? '$n مرسلين'
          : '$n مرسل';
      return localizeDigits('من $range · $c');
    }
    return localizeDigits(
      'From $range · ${n == 1 ? '1 sender' : '$n senders'}',
    );
  }

  String get importNoneChosen =>
      ar ? 'اختار مرسل واحد على الأقل' : 'Choose at least one sender';
  String get importAlready => ar ? 'متضاف' : 'Already added';
  String get importNoAccount => ar ? 'مفيش حساب' : 'No account';
  String get importClearTicks => ar ? 'شيل العلامات' : 'Untick all';
  String get importClose => ar ? 'تمام' : 'Done';
  String importDone(int n) => localizeDigits(
    localizeDigits(
      ar ? 'اتضاف $n' : (n == 1 ? 'Added 1 entry' : 'Added $n entries'),
    ),
  );
  String importResult(int added, int already, int bad) => localizeDigits(
    ar
        ? 'اتضاف $added · كان موجود $already · مش عارفينه $bad'
        : 'Added $added · already here $already · could not place $bad',
  );
  /// Under a row the account refused: it is on this phone, not on the account,
  /// and it stays here until he fixes it.
  String get notOnAccount =>
      ar ? 'مش على الحساب' : 'Not on the account';

  String get importNothingPicked =>
      ar ? 'مفيش حاجة مختارة' : 'Nothing selected';

  /// The rows the account would not take. Said in the dialog that would
  /// otherwise have called them added: the count above is what the ledger
  /// holds, and this is what it does not, with the database's own sentence
  /// under it.
  String importRefused(int n) => localizeDigits(
    ar
        ? '$n من الصفوف الحساب رفضها، وهي في الليستة ومعلّمة:'
        : (n == 1
              ? 'The account refused 1 row. It is on the list, marked:'
              : 'The account refused $n rows. They are on the list, marked:'),
  );

  // ---- The notice the automation posts when it records something ----
  /// One recording: the merchant is the headline, the money and the account
  /// are the line under it.
  /// The headline of one recording. A message that named no shop still has to
  /// say something: "Recorded:" with nothing after it was the title over a
  /// purchase, and it read as a mistake.
  String autoWroteOne(String merchant, {bool outgoing = true}) {
    final String what = merchant.trim().isNotEmpty
        ? merchant
        : (outgoing
              ? (ar ? 'مصروف' : 'money spent')
              : (ar ? 'دخل' : 'money in'));
    return localizeDigits(ar ? 'اتسجل: $what' : 'Recorded: $what');
  }

  /// Several recordings in one go, counted the way Arabic counts them.
  String autoWroteMany(int n) {
    if (ar) {
      if (n == 2) return 'اتسجلت حركتين';
      if (n <= 10) return 'اتسجلت $n حركات';
      return localizeDigits('اتسجلت $n حركة');
    }
    return localizeDigits(
      n == 1 ? '1 movement recorded' : '$n movements recorded',
    );
  }

  /// Which way the money went is part of the sentence, not something he has to
  /// infer from a sign: "into" for money arriving, "from" for money leaving.
  String autoWroteInto(
    String amount,
    String currency,
    String account, {
    bool outgoing = true,
  }) => localizeDigits(
    ar
        ? (outgoing
              ? '$amount $currency من $account'
              : '$amount $currency في $account')
        : (outgoing
              ? '$amount $currency from $account'
              : '$amount $currency into $account'),
  );

  String autoWroteMore(int n) =>
      localizeDigits(ar ? 'و$n كمان' : 'and $n more');

  /// Why the Add button is quiet, said before he taps rather than after.
  String get importTickHint => ar
      ? 'علّم على الرسايل اللي عايز تضيفها'
      : 'Tick the messages you want to add';
  String importFound(int n) {
    if (ar) {
      if (n == 0) return 'مفيش رسايل تتضاف';
      if (n == 1) return 'رسالة واحدة جاهزة';
      if (n == 2) return 'رسالتين جاهزين';
      if (n <= 10) return '$n رسايل جاهزة';
      return localizeDigits('$n رسالة جاهزة');
    }
    return n == 0
        ? 'Nothing to add'
        : (n == 1 ? '1 message ready' : '$n messages ready');
  }

  String importCommit(int n) {
    if (ar) {
      if (n == 0) return 'ضيف';
      if (n == 1) return 'ضيف رسالة';
      if (n == 2) return 'ضيف رسالتين';
      if (n <= 10) return 'ضيف $n رسايل';
      return localizeDigits('ضيف $n رسالة');
    }
    return localizeDigits(
      n == 0 ? 'Add' : (n == 1 ? 'Add 1 message' : 'Add $n messages'),
    );
  }

  // ---- The accounts the automation reads from ----
  String get autoAccounts => ar ? 'الحسابات' : 'Accounts';
  String get autoAccountsEmpty =>
      ar ? 'لسه مفيش حسابات متوصلة' : 'No accounts linked yet';
  String autoFedBy(String senders) =>
      localizeDigits(ar ? 'بيقرا من $senders' : 'Reads from $senders');

  /// The Accounts list says which accounts the messages feed, so the two
  /// places are visibly one model.
  String get fromMessages => ar ? 'من الرسايل' : 'From messages';

  // ---- Teaching a message the reader could not finish ----
  String get teachTitle => ar ? 'علّمها الرسالة دي' : 'Teach this message';
  String get teachWhyNoAmount =>
      ar ? 'الرسالة مفيهاش مبلغ واضح' : 'The message has no clear amount';
  String get teachWhyNoDirection => ar
      ? 'الرسالة مش بتقول الفلوس خرجت ولا دخلت'
      : 'The message does not say which way the money went';
  String teachWhy(String reason) {
    if (reason == 'no amount') return teachWhyNoAmount;
    if (reason == 'no direction') return teachWhyNoDirection;
    // The web page's own reason, and the one he will see most: a sender no
    // bank on the list accepts.
    if (reason == 'sender not allowed') {
      return ar
          ? 'المرسل مش في قايمة أي بنك'
          : 'The sender is not on any bank\'s list';
    }
    if (reason == 'no account')
      return ar ? 'مفيش حساب للبنك ده' : 'No account for that bank yet';
    return ar ? 'الرسالة مش واضحة' : 'The message could not be read';
  }

  String get teachAmount => ar ? 'المبلغ' : 'Amount';
  String get teachDirection => ar ? 'الاتجاه' : 'Which way';
  String get teachOut => ar ? 'خرج' : 'Out';
  String get teachIn => ar ? 'دخل' : 'In';
  String get teachAccount => ar ? 'الحساب' : 'Account';
  String get teachMerchant =>
      ar ? 'المحل أو الطرف التاني' : 'Merchant or counterparty';
  String get teachSave => ar ? 'احفظها' : 'Save it';
  String get teachSkip => ar ? 'مش حركة فلوس' : 'Not a money message';
  String get teachAmountNeeded => ar ? 'اكتب المبلغ' : 'Enter an amount';
  String get teachAccountNeeded => ar ? 'اختار الحساب' : 'Pick an account';
  String get smsReviewTitle =>
      ar ? 'صفوف محتاجة حسابك' : 'ROWS THAT NEED AN ACCOUNT';
  String get smsReviewHint => ar
      ? 'الرسالة دي مجابتش حساب مؤكد، فمفيش رصيد اتغيّر. اختار الحساب وهي تنزل عليه.'
      : 'This message named no confirmed account, so no balance moved. Pick one and the row lands on it.';
  String get smsReviewPick => ar ? 'اختار الحساب' : 'Pick account';
  String get teachLearned =>
      ar ? 'اتعلمت الاتجاه للمرسل ده' : 'Learned the direction for this sender';
  String get teachSkipped => ar ? 'اتشالت من القايمة' : 'Taken off the list';

  /// "Link and add": the web page's one-tap answer to a sender it has never
  /// been told to accept.
  String get autoBanksLabel => ar ? 'البنوك' : 'Banks';
  String get autoInto => ar ? 'بيتسجل في' : 'Into';
  String get autoNoAccountForBank =>
      ar ? 'مفيش حساب للبنك ده لسه' : 'No account for this bank yet';
  String get autoAccountGone =>
      ar ? 'الحساب اللي اخترته مش موجود' : 'The account you chose is gone';
  String get autoReadsSms =>
      ar ? 'يقرأ رسايل البنك' : 'Reads the bank text messages';
  String get autoReadsApp =>
      ar ? 'يقرأ اللي تطبيق البنك بيظهره' : 'Reads what the bank app shows';
  String get autoNoBankApp =>
      ar ? 'مفيش تطبيق بنك على الموبايل' : 'No bank app found on this phone';
  String get autoNoSenders =>
      ar ? 'مفيش أرقام مقبولة لسه' : 'No senders accepted yet';

  /// Above the account chips, so they cannot be mistaken for senders.
  String get autoGoesInto => ar ? 'بيتسجل في' : 'Goes into';

  /// The rules he taught, listed on the bank they belong to.
  String get autoRulesTaught => ar ? 'قواعد علّمتها' : 'Rules you taught';

  /// A bank that reads but has nowhere to write must say so where the switch is.
  String get autoNoAccountWarn => ar
      ? 'الرسايل هتستنى: مفيش حاجة بتتسجل لحد ما تختار حساب تحت.'
      : 'Messages will wait: nothing is written until you pick an account below.';
  String get autoRemoveBank => ar ? 'شيل البنك ده' : 'Remove this bank';
  String get autoAddBank => ar ? 'ضيف بنك' : 'Add a bank';

  /// A sender the phone holds messages from, which no bank on the page claims.
  /// It is offered as a bank rather than dropped, because a bank he uses that
  /// is not in our catalog is still his bank.
  String autoSuggested(int count, String sender) {
    // Arabic counts by one, two, a few, and many; and a sender is not "linked
    // to a bank", it simply has not become an account yet.
    final String many = ar
        ? (count == 1
              ? 'رسالة واحدة'
              : (count == 2
                    ? 'رسالتين'
                    : (count <= 10 ? '$count رسائل' : '$count رسالة')))
        : (count == 1 ? '1 message' : '$count messages');
    return ar
        ? '$sender · $many · مش متضاف كحساب'
        : '$sender · $many · not an account yet';
  }



  /// Google sign-in, shown only in a build that has a client for it.
  /// A copy of this account's ledger that the phone set aside when another
  /// account opened on it. Only ever the signed-in account's own copies.
  String get stashTitle => ar ? 'نسخة محفوظة' : 'A copy on this phone';

  String get stashBody => ar
      ? 'لما دخلت بحساب تاني على التليفون ده، بيانات الحساب ده اتحفظت هنا. تقدر ترجّعها.'
      : 'When another account opened on this phone, this account\'s data was kept here. You can put it back.';

  String stashContents(DateTime? at, int accounts, int entries, int pending) {
    // The month by its name, like every other date here: a numeric date inside
    // an Arabic sentence reorders itself and reads as neither date nor time.
    final String when = at == null
        ? ''
        : '${at.day} ${(ar ? kMonthNamesAr : kMonthNames)[at.month - 1]} ${at.year}';
    final String parts = ar
        ? '$accounts حساب · $entries حركة'
        : '$accounts account(s) · $entries movement(s)';
    final String waits = pending == 0
        ? ''
        : (ar ? ' · $pending لسه ما وصلش للسيرفر' : ' · $pending not sent yet');
    return localizeDigits(
      when.isEmpty ? '$parts$waits' : '$when · $parts$waits',
    );
  }

  String get stashRestoreGo => ar ? 'رجّعها' : 'Put it back';

  String get stashRestored => ar
      ? 'رجعت. اللي كان لسه ما وصلش بيدأ يطلع للسيرفر دلوقتي.'
      : 'Restored. What had not been sent is going to the server now.';

  String get stashRestoreFailed => ar
      ? 'النسخة ما رجعتش. جرّب تاني.'
      : 'The copy could not be put back. Try again.';

  String get googleContinue => ar ? 'كمّل بجوجل' : 'Continue with Google';

  /// The landing's two methods. The email form is behind this button, not on
  /// the first screen: two tabs over one form was the thing he asked to end.
  String get authContinueEmail =>
      ar ? 'كمّل بالإيميل' : 'Continue with email';

  /// The badge on the method he used last. Stored on the phone, not on the
  /// server: it is about this device, not about the account.
  String get authLastUsed => ar ? 'آخر استخدام' : 'Last used';

  /// The terms line. The two link words are found inside this sentence and made
  /// tappable, so the sentence itself stays one translatable string.
  String get authTermsLine => ar
      ? 'بالمتابعة، أنت بتوافق على الشروط وسياسة الخصوصية'
      : 'By continuing you agree to the Terms and Privacy Policy';

  /// The words inside [authTermsLine] that are links.
  String get authTermsWord => ar ? 'الشروط' : 'Terms';
  String get authPrivacyWord => ar ? 'سياسة الخصوصية' : 'Privacy Policy';

  String get googleFailed => ar
      ? 'الدخول بجوجل ما كملش. جرب تاني، أو دخل بالإيميل.'
      : 'Google sign-in did not finish. Try again, or sign in with your email.';

  /// Google refused the app itself: the signing certificate this build carries
  /// is not registered for the package name in the Google Cloud project. That
  /// is a fact he can act on, so it is said plainly instead of "failed".
  String get googleKeyNotRegistered => ar
      ? 'جوجل مش عارف التطبيق ده: بصمة التوقيع مش مسجلة في مشروع جوجل.'
      : "Google does not recognise this build: its signing fingerprint is not registered in the Google project.";
  String get googleCancelled => ar
      ? 'الدخول بجوجل اتقفل قبل ما يكمل.'
      : 'Google sign-in was closed before it finished.';

  /// The collapsed row: how many senders wrote to him, one line, closed.
  String autoSendersRow(int n) => localizeDigits(
    localizeDigits(
      ar
          ? 'مرسلين لقيتهم في رسايلك · $n'
          : 'Senders found in your messages · $n',
    ),
  );

  String get autoSendersPickTitle =>
      ar ? 'مين فيهم بنك؟' : 'Which of these are banks?';

  String get autoSendersPickBody => ar
      ? 'اختار اللي بيبعتلك فلوس، وهما بس اللي هيتعملهم حسابات.'
      : 'Pick the senders that send you money. Only those become accounts.';

  String get autoSendersSuggested =>
      ar ? 'أقرب إنهم بنوك' : 'Most likely banks';

  String get autoSendersOthers => ar ? 'الباقي' : 'Everything else';

  String autoSendersAdd(int n) => localizeDigits(
    ar
        ? (n == 0 ? 'اختار مرسل' : 'ضيف $n')
        : (n == 0 ? 'Pick a sender' : 'Add $n'),
  );

  String get autoSuggestedTitle =>
      ar ? 'بنوك لقيتها في رسايلك' : 'Banks found in your messages';

  String get autoSuggestedAdd => ar ? 'ضيفه' : 'Add';

  String get autoNoBanks => ar
      ? 'لسه مفيش بنوك. ضيف بنك تحت، أو ضيف حساب من شاشة الحسابات وهو بيظهر هنا لوحده.'
      : 'No banks yet. Add one below, or add an account from the Accounts screen and it appears here by itself.';
  String get autoLinkAndAdd => ar ? 'اربط وضيف' : 'Link and add';
  String get autoLinkTitle =>
      ar ? 'يتسجل في أنهي حساب؟' : 'Which account does it go into?';
  String get autoLinkNoAccount => ar
      ? 'ضيف حساب الأول من شاشة الحسابات.'
      : 'Add an account first, from the Accounts screen.';
  String get autoLinkToast => ar
      ? 'المرسل اتاربط، والرسالة اتسجلت.'
      : 'The sender is linked and the message is in.';
  String smsReport(int written, int held) {
    if (ar) {
      final String w = written == 0
          ? 'مفيش حركة جديدة'
          : (written == 1 ? 'اتسجلت حركة واحدة' : 'اتسجلت $written حركات');
      if (held == 0) return w;
      return localizeDigits('$w · $held مستنية تتعلم');
    }
    final String w = written == 1 ? 'wrote 1 entry' : 'wrote $written entries';
    if (held == 0) return w;
    return localizeDigits('$w · $held waiting');
  }

  String autoSources(int n) {
    if (ar) {
      if (n == 1) return 'مصدر واحد';
      if (n == 2) return 'مصدرين';
      if (n >= 3 && n <= 10) return '$n مصادر';
      return localizeDigits('$n مصدر');
    }
    return localizeDigits(n == 1 ? '1 source' : '$n sources');
  }

  String get accountLabel => ar ? 'الحساب' : 'Account';
  String get accountNone => ar ? 'مفيش حساب متوصل' : 'No account connected';
  String get accountNoneBody => ar
      ? 'تسجيل الدخول شغال. لسه مفيش حاجة بتتقري من الحساب.'
      : 'Signing in works. Nothing is read from your account yet.';
  String get signInLabel => ar ? 'تسجيل الدخول' : 'Sign in';
  String get aboutLabel => ar ? 'عن التطبيق' : 'About';
  String get versionLabel => ar ? 'الإصدار' : 'Version';
  String get payLabel => ar ? 'ادفع' : 'Pay';
  String get paidTag => ar ? 'مدفوع' : 'Paid';
  String get payTitle => ar ? 'ادفع الفاتورة' : 'Pay bill';
  String get payAmountLabel => ar ? 'المبلغ' : 'Amount';
  String get paidFrom => ar ? 'مدفوع من' : 'Paid from';
  String get payDateLabel => ar ? 'التاريخ' : 'Date';
  String get recordPayment => ar ? 'سجّل الدفع' : 'Record payment';
  String get paymentRecorded => ar ? 'الدفع اتسجل' : 'Payment recorded';

  /// Pay marks the bill, it does not write a transaction: the bank's message
  /// does that. Saying "payment recorded" over a mark that wrote no row was the
  /// sentence that made the duplicate look right.
  String get billMarkedPaid =>
      ar ? 'الفاتورة اتعلّمت مدفوعة' : 'Bill marked paid';

  /// The line a bill carries when he marked it paid himself and no transaction
  /// exists: a cash payment never has one, and the gap has to be said out loud
  /// rather than left as a silent hole in the ledger.
  String get billPaidByHand => ar
      ? 'علّمتها مدفوعة بنفسك، ومفيش حركة مسجّلة ليها.'
      : 'You marked this paid yourself, and no transaction is recorded for it.';
  String get deletePayment => ar ? 'امسح الدفع' : 'Delete payment';
  String get paymentDeleted => ar ? 'الدفع اتمسح' : 'Payment deleted';
  String get gotIt => ar ? 'تمام' : 'Got it';

  /// A refusal that came back from a save: one title, one button, the reason in
  /// between in the words of whoever refused it.
  String get refusalTitle => ar ? 'مش اتحفظ' : 'Not saved';

  /// The account has not answered yet: a shape, never an empty state.
  String get loading => ar ? 'بنجيب بياناتك' : 'Loading your account';
  String get assistantTitle => ar ? 'المساعد' : 'Assistant';
  String get authCheckEmailTitle => ar ? 'اتعمل حسابك' : 'Your account is made';
  String authCheckEmailBody(String email) => ar
      ? 'بعتنالك لينك تأكيد على $email. افتح اللينك وهترجع هنا مسجل الدخول، وحسابك يبدأ من هناك.'
      : 'A confirmation link is on its way to $email. Open it and you land back here signed in, and your account starts from there.';
  String get authResend => ar ? 'ابعت اللينك تاني' : 'Send the link again';
  String get authResent => ar ? 'بعتناه تاني. لو مش لاقيه، بص في السبام.' : 'Sent again. If it is not there, look in spam.';
  String get authResendFailed =>
      ar ? 'معرفناش نبعت تاني دلوقتي. جرّب بعد شوية.' : 'Could not send it again just now. Try in a little while.';
  String get authBackToSignIn => ar ? 'رجوع' : 'Back';



  /// The read did not finish. Said plainly, with a retry beside it.
  String get loadFailedTitle =>
      ar ? 'مقدرناش نجيب بياناتك' : 'Could not load your account';

  String get retry => ar ? 'حاول تاني' : 'Try again';

  String get refusalOk => ar ? 'حسناً' : 'OK';
  String get orphanPayment => ar
      ? 'فيه دفعة الشهر ده مش مربوطة بفاتورة.'
      : 'A payment this month is not linked to a bill.';
  String get errDuplicateBill =>
      ar ? 'فيه فاتورة بالاسم ده.' : 'A bill with that name already exists.';
  String deletePaymentQ(String amount, String name, String date) =>
      localizeDigits(
        ar
            ? 'تمسح دفعة $amount لـ$name بتاريخ $date؟'
            : 'Delete the $amount $name payment from $date?',
      );
  String clearedMarks(int n) => localizeDigits(
    ar
        ? 'اتمسح $n تعليم مدفوع: مفيش دفعة وراهم.'
        : '$n paid ${n == 1 ? 'mark was' : 'marks were'} cleared, because no payment backed ${n == 1 ? 'it' : 'them'}.',
  );
  String get themeLabel => ar ? 'المظهر' : 'Theme';
  String get lightLabel => ar ? 'فاتح' : 'Light';
  String get darkLabel => ar ? 'غامق' : 'Dark';
  String get languageLabel => ar ? 'اللغة' : 'Language';
  String get savedSpaceLabel => ar ? 'المساحة المحفوظة' : 'Saved space';
  String get storageNote => ar
      ? 'الملف بيتكتب على الجهاز، وممكن تبعته أو تفتحه من بره التطبيق.'
      : 'The file is written on the device, and you can share it or open it outside the app.';
  String get closingLine =>
      ar ? 'مفيش ربط ببنك.' : 'Nothing connects to a bank.';
  String get notSavedTitle =>
      ar ? 'مش متحفظ على الجهاز' : 'Not saved on this device';
  String get notSavedBody => ar
      ? 'المساحة المحفوظة خلصت أو مش متاحة، فالتغيير ده على الشاشة بس.'
      : 'Storage is full or unavailable, so this change is only on screen.';
  // The account's own refusal, which used to be recorded and never shown: the
  // change looked saved until the next launch read the row it never managed to
  // write.
  String get profileRefusedTitle => ar
      ? 'التغيير ده ماوصلش لحسابك'
      : 'This change did not reach your account';
  String get profileRefusedBody => ar
      ? 'الحساب رفض الحفظ، والتغيير على الجهاز ده بس. الرسالة من السيرفر:'
      : 'The account refused the save, so this change is only on this device. What the server said:';
  String get closeLabel => ar ? 'اقفل' : 'Close';
  String get exportLabel => ar ? 'تصدير' : 'Export';
  String get copyCsv => ar ? 'انسخ CSV' : 'Copy CSV';
  String get downloadCsv => ar ? 'نزّل CSV' : 'Download CSV';
  String get copiedToast => ar ? 'اتنسخ' : 'Copied';
  String get copyFailed => ar ? 'مقدرتش ينسخ' : 'Could not copy';

  String get profileTitle => ar ? 'الملف' : 'Profile';
  String get photoAdd => ar ? 'صورة' : 'Photo';
  // A new account has no name and no phone until he adds them: the app does
  // not invent either.
  String get profileAddName => ar ? 'ضيف اسمك' : 'Add your name';
  String get profileAddPhoto => ar ? 'ضيف صورة' : 'Add a photo';
  String get profileRemovePhoto => ar ? 'شيل الصورة' : 'Remove photo';
  String get profilePhotoSaved => ar ? 'اتحفظت الصورة' : 'Photo saved';
  String get profilePhotoRemoved => ar ? 'اتشالت الصورة' : 'Photo removed';
  String goalIn(String cur) =>
      localizeDigits(ar ? 'الهدف بالـ $cur' : 'Goal in $cur');
  String maxChars(int n) => localizeDigits(ar ? 'بحد أقصى $n' : 'up to $n');
  String get profileEditTitle => ar ? 'بياناتك' : 'Your details';
  String get edit => ar ? 'عدّل' : 'Edit';
  String get profileNameLabel => ar ? 'الاسم' : 'Name';

  /// The same name in English, so the report and the English screens print it
  /// the way that language reads it. Either field can be empty; the screens
  /// take the one that matches, then the other.
  String get profileAddNameEn =>
      ar ? 'ضيف الاسم بالإنجليزي' : 'Add the name in English';

  /// The quiet line under the one name field: the second language's name is
  /// only there if he wants a different one, not because the form asks twice.
  String get photoCamera => ar ? 'صوّر دلوقتي' : 'Take a photo';
  String get photoGallery => ar ? 'من المعرض' : 'Choose from gallery';
  String get photoRemove => ar ? 'امسح الصورة' : 'Remove the picture';
  String get photoDenied => ar
      ? 'مش قادر أوصل للكاميرا أو المعرض. الصورة مش ضرورية، وحرفك الأول شغال.'
      : 'I could not reach the camera or the gallery. The picture is optional, and your initial still works.';
  String get newCategory => ar ? 'تصنيف جديد' : 'New category';
  String get newCategoryHint => ar ? 'اسم التصنيف' : 'Category name';
  String get pickIcon => ar ? 'اختار أيقونة' : 'Pick an icon';
  String get iconSearchHint =>
      ar ? 'دوّر على أيقونة بالاسم' : 'Search icons by name';
  String get iconPreviewLabel =>
      ar ? 'بالحجم اللي هيظهر بيه' : 'At the size it is drawn';
  String get iconNoMatch => ar
      ? 'مفيش أيقونة بالاسم ده. جرّب كلمة تانية.'
      : 'No icon by that name. Try another word.';
  String get iconChange => ar ? 'غيّر الأيقونة' : 'Change the icon';
  String get iconBrowse => ar ? 'اتفرج على الأيقونات' : 'Browse the icons';

  /// The name of a Material glyph as it reads in a sentence: `fitness_center`
  /// becomes `fitness center`.
  String iconName(String id) =>
      id.startsWith('md:') ? id.substring(3).replaceAll('_', ' ') : id;
  String get iconAppMarks => ar ? 'أيقونات التطبيق' : 'The app\'s own marks';

  // The category tree in Settings: every category with its icon, and every
  // change in one place.
  String get categoriesTitle => ar ? 'التصنيفات' : 'Categories';
  String get categoriesSub => ar
      ? 'كل تصنيف وأيقونته. من هنا تضيف وتغيّر وتنقل وتمسح.'
      : 'Every category and its icon. Add, change, move and delete from here.';
  String get mainCategoryLabel => ar ? 'تصنيف رئيسي' : 'Main category';
  String get addCategoryAction => ar ? 'ضيف تصنيف' : 'Add a category';
  String childCount(int n) {
    // Arabic: one, two, a few, then the singular again from eleven up. "١٢
    // تصنيفات فرعية" is not Arabic; "١٢ تصنيف فرعي" is.
    if (ar) {
      if (n == 1) return 'تصنيف فرعي واحد';
      if (n == 2) return 'تصنيفين فرعيين';
      if (n <= 10) return '$n تصنيفات فرعية';
      return localizeDigits('$n تصنيف فرعي');
    }
    return localizeDigits(n == 1 ? '1 sub-category' : '$n sub-categories');
  }

  String get noCategoriesYet => ar
      ? 'مفيش تصنيفات لسه. ضيف أول واحد.'
      : 'No categories yet. Add the first one.';

  /// The main category a new category sits under. The web app has no such
  /// control, so this wording is new; it is the one label here not taken from
  /// the shipped Arabic.
  String get parentLabel => ar ? 'تحت تصنيف' : 'Under';
  String get categoryAdded => ar ? 'التصنيف اتضاف' : 'Category added';

  // Managing the categories from the picker: rename, move, delete.
  String get manageCategories => ar ? 'عدّل' : 'Edit';
  String get manageDone => ar ? 'خلصت' : 'Done';
  String get rename => ar ? 'غيّر الاسم' : 'Rename';
  String get editCategoryTitle => ar ? 'عدّل التصنيف' : 'Edit category';
  String get emojiLabel => ar ? 'إيموجي' : 'Emoji';
  String get emojiHint => ar ? 'اختياري' : 'optional';
  String get pictureLabel => ar ? 'صورة من تليفونك' : 'Picture from your phone';
  String get pictureSaved => ar ? 'صورة متحفظة' : 'Picture saved';
  String get pictureRemove => ar ? 'شيل الصورة' : 'Remove the picture';
  String get pictureWebOnly => ar
      ? 'الصورة بتتختار من على التليفون. هنا في المتصفح مش متاح.'
      : 'A picture is chosen on the phone. The browser build cannot open a chooser.';
  String get pictureFailed =>
      ar ? 'الصورة مجتش' : 'The picture did not come through';
  String get moveCategory => ar ? 'نقله' : 'Move';
  String get moveUp => ar ? 'فوق شوية' : 'Move up';
  String get moveDown => ar ? 'تحت شوية' : 'Move down';
  String get moveGroupLabel => ar ? 'تحت تصنيف' : 'Group';
  String get deleteCategory => ar ? 'امسح التصنيف' : 'Delete category';
  String get pickDestination => ar ? 'هتتنقل فين؟' : 'Move them to';

  /// How many entries the deletion will move. Counted the way Arabic counts.
  String deleteCategoryBody(int n) {
    if (ar) {
      if (n == 0) return 'مفيش حركات بتستخدم التصنيف ده. امسحه لو مش محتاجه.';
      if (n == 1)
        return localizeDigits(
          'حركة واحدة بتستخدم التصنيف ده. هتتنقل للتصنيف اللي تختاره.',
        );
      if (n == 2)
        return localizeDigits(
          'حركتين بيستخدموا التصنيف ده. هيتنقلوا للتصنيف اللي تختاره.',
        );
      if (n <= 10)
        return localizeDigits(
          '$n حركات بيستخدموا التصنيف ده. هيتنقلوا للتصنيف اللي تختاره.',
        );
      return localizeDigits(
        '$n حركة بتستخدم التصنيف ده. هتتنقل للتصنيف اللي تختاره.',
      );
    }
    if (n == 0) return 'No entries use this category. You can delete it.';
    return n == 1
        ? '1 entry uses this category. It will move to the one you pick.'
        : '$n entries use this category. They will move to the one you pick.';
  }

  /// The delete walk: one entry at a time, each with its own destination.
  String deleteWalkProgress(int i, int n) =>
      localizeDigits(ar ? 'حركة $i من $n' : 'Entry $i of $n');
  String get pickForEntry => ar ? 'هتتنقل فين؟' : 'Where should this go?';
  String get next => ar ? 'التالي' : 'Next';
  String get deleteCategoryEmpty => ar
      ? 'مفيش حركات على التصنيف ده. أمسحه؟'
      : 'No entries use this category. Delete it?';
  String get deleteCancelledNothingChanged =>
      ar ? 'مفيش حاجة اتغيرت' : 'Nothing changed';
  String get deleteNeedsDestination =>
      ar ? 'اختار تصنيف تتنقل له الأول' : 'Pick where they go first';
  String get categoryRenamed => ar ? 'الاسم اتغير' : 'Name changed';
  String get categoryMoved => ar ? 'التصنيف اتنقل' : 'Category moved';
  String categoryDeleted(int n) {
    if (ar) {
      if (n == 0) return 'التصنيف اتمسح';
      if (n == 1) return 'التصنيف اتمسح، وحركة واحدة اتنقلت';
      if (n == 2) return 'التصنيف اتمسح، وحركتين اتنقلوا';
      if (n <= 10) return 'التصنيف اتمسح، و$n حركات اتنقلوا';
      return localizeDigits('التصنيف اتمسح، و$n حركة اتنقلت');
    }
    return n == 0
        ? 'Category deleted'
        : (n == 1
              ? 'Category deleted, 1 entry moved'
              : 'Category deleted, $n entries moved');
  }

  String get categoryExisted =>
      ar ? 'التصنيف ده موجود بالفعل' : 'That category already exists';
  String get suggestedLabel =>
      ar ? 'مقترح من حركاتك' : 'Suggested from your entries';
  String get suggestedBecause => ar
      ? 'أكتر تصنيف استخدمته مع المحل ده'
      : 'the category you use most for this merchant';
  String get signInTitle => ar ? 'ادخل على حسابك' : 'Sign in to your account';
  String get signInBody => ar
      ? 'حسابك هو اللي فيه بياناتك. التطبيق مش بيفتح من غير ما السيرفر يرد.'
      : 'Your data lives on your account. The app does not open until the server answers.';
  String get passwordLabel => ar ? 'كلمة السر' : 'Password';
  String get signInSubmit => ar ? 'دخول' : 'Sign in';
  String get signInBusy => ar ? 'بيحاول...' : 'Signing in...';
  String get signInNote => ar
      ? 'كلمة السر مش بتتخزن ومش بتتسجل. الجلسة بتتحفظ كرمز دخول بس.'
      : 'Your password is never stored or logged. Only the session token is kept.';
  String get cannotReachServer => ar
      ? 'مش قادر يوصل للسيرفر. اتأكد من النت وجرب تاني.'
      : 'Cannot reach the server. Check the connection and try again.';
  String get signedInToast => ar ? 'دخلت' : 'Signed in';

  // ---- Account: the web build's own words ----
  String get authNewHere =>
      ar ? 'جديد؟ اعمل حساب' : 'New here? Create an account';
  String get authHave =>
      ar ? 'عندك حساب؟ سجّل الدخول' : 'Already have an account? Sign in';
  String get authSignupTitle => ar ? 'إنشاء حساب' : 'Create account';
  String get authSignupSub => ar
      ? 'بياناتك هتتحفظ في حسابك وتظهر على أي جهاز'
      : 'Your data is saved to your account and shows on any device';
  String get authCreate => ar ? 'إنشاء حساب' : 'Create account';
  String get authConfirm => ar ? 'تأكيد الباسورد' : 'Confirm password';
  String get authPwShort => ar
      ? 'الباسورد لازم ٨ حروف على الأقل'
      : 'Password must be at least 8 characters';
  String get authPwDiff =>
      ar ? 'الباسوردين مش متطابقين' : 'The passwords do not match';
  String get authNameTaken =>
      ar ? 'الاسم ده محجوز، جرّب غيره' : 'That username is taken, try another';
  String get authEmailBad => ar ? 'اكتب إيميل صحيح' : 'Enter a valid email';
  String get authUserLabel => ar ? 'اسم المستخدم' : 'Username';
  String get authUserBad => ar
      ? 'اسم المستخدم ٣ لـ ٢٠ حرف إنجليزي أو أرقام أو . _'
      : 'Username is 3 to 20 letters, numbers, or . _';
  String get authWait => ar ? 'لحظة…' : 'One moment…';
  String get authBad =>
      ar ? 'الإيميل أو الباسورد غلط' : 'Wrong email or password';
  String get authLim => ar
      ? 'محاولات كتير، جرّب بعد ربع ساعة'
      : 'Too many attempts, try again in 15 minutes';
  // The address exists but was never confirmed: the way in is the link in the
  // mail, not a different password.
  // The session ended on its own - a cleared browser, a restored phone - and
  // the gate is the honest place to say it rather than an empty Home.
  String get authSessionEnded => ar
      ? 'الجلسة قفلت لوحدها. سجّل دخول تاني وكل بياناتك زي ما هي.'
      : 'The session ended on its own. Sign in again and your data is as it was.';
  String get authUnconfirmed => ar
      ? 'أكد إيميلك الأول من اللينك اللي بعتناه، وبعدين سجّل دخول'
      : 'Confirm your email first with the link we sent, then sign in';
  String get authNet => ar
      ? 'مفيش اتصال بالإنترنت. لازم نت لأول تسجيل دخول'
      : 'No connection. You need internet for the first sign-in';
  String get authForgot => ar ? 'نسيت الباسورد؟' : 'Forgot password?';
  String get authForgotTitle => ar ? 'إعادة تعيين الباسورد' : 'Reset password';
  String get authForgotSub => ar
      ? 'اكتب إيميلك وهنبعتلك لينك لإعادة التعيين'
      : 'Enter your email and we will send a reset link';
  String get authSend => ar ? 'ابعت اللينك' : 'Send reset link';
  String get authSent => ar
      ? 'لو الإيميل ده عليه حساب، هيوصلك لينك. شوف الإنبوكس والسبام.'
      : 'If that email has an account, a reset link is on its way. Check your inbox and spam.';
  String get authMailFail => ar
      ? 'تعذر إرسال الإيميل، جرّب تاني بعد شوية'
      : 'Could not send the email, try again in a bit';
  String get authSignInTitle => ar ? 'دخول' : 'Sign in';
  String get authSignInSub => ar
      ? 'بياناتك بتتحفظ في حسابك وبتظهر على أي جهاز'
      : 'Your data is saved to your account and shows on any device';

  // ---- App lock ----
  String get lockTitle => ar ? 'اكتب الرقم السري' : 'Enter your passcode';
  String get lockBody => ar
      ? 'التطبيق مقفول على التليفون ده.'
      : 'The app is locked on this phone.';
  String get lockWrong =>
      ar ? 'الرقم السري غلط. جرب تاني.' : 'Wrong passcode. Try again.';
  String get lockUseBio => ar ? 'استخدم البصمة' : 'Use fingerprint';
  String get lockBioReason => ar ? 'افتح مونيدي' : 'Unlock Moneyday';
  String get lockBioFailed => ar
      ? 'مش نفع. استخدم الرقم السري.'
      : 'That did not work. Use your passcode.';
  String get lockBioUnavailable => ar
      ? 'التليفون ده مفيهوش بصمة متسجلة. استخدم الرقم السري.'
      : 'This phone has no fingerprint set up. Use your passcode.';
  String get lockForgot => ar ? 'نسيت الرقم؟' : 'Forgot passcode?';
  String get lockForgotTitle => ar ? 'لو نسيت الرقم' : 'If you forget it';
  String get lockForgotBody => ar
      ? 'ادخل على حسابك واتأكد إنك إنت، وبعدها تحط رقم جديد. مفيش حاجة بتضيع.'
      : 'Sign in to your account to prove it is you, then set a new passcode. Nothing is lost.';
  String get lockResetSignIn =>
      ar ? 'ادخل واعمل رقم جديد' : 'Sign in and set a new passcode';
  // ---- Passcode reset by emailed code ----
  String get resetPwTitle => ar ? 'باسورد جديد' : 'New password';
  String get resetPwIntro => ar
      ? 'بنفس الطريقة: كود على إيميل حسابك، وبعدها باسورد جديد. الكود بيروح على الإيميل اللي على حسابك.'
      : 'The same way: a code to your account email, then a new password. The code goes to the address on your account.';
  String get resetPwLabel => ar ? 'الباسورد الجديد' : 'New password';
  String get resetPwConfirm => ar ? 'الباسورد تاني' : 'New password again';
  String get resetPwSave => ar ? 'احفظ الباسورد' : 'Save password';
  String get resetPwFailed => ar
      ? 'مش قادر يغيّر الباسورد. الكود ممكن يكون انتهى، اطلب واحد تاني.'
      : 'Could not change the password. The code may have expired, ask for another one.';
  String get resetPwDoneTitle => ar ? 'اتغيّر' : 'Changed';
  String get resetPwDone =>
      ar ? 'الباسورد اتغيّر.' : 'Your password is changed.';
  String get resetPwDoneBody => ar
      ? 'ادخل بالباسورد الجديد من شاشة الدخول.'
      : 'Sign in with the new password from the sign-in screen.';
  String get resetPasscodeStart => ar ? 'نسيت الباسكود' : 'Reset your passcode';
  String get resetPwStart => ar ? 'نسيت الباسورد' : 'Reset your password';
  String get resetCodeTitle => ar ? 'اكتب الكود' : 'Enter the code';

  /// A condition, not a claim: the server never tells the app whether it sent
  /// anything, so this says where to look if the address is the right one.
  String resetSentTo(String masked) {
    // First-strong isolation around the address: it is Latin inside an Arabic
    // sentence, and without this the bullets and the domain can reorder
    // against the words around them.
    final String a = '\u2068$masked\u2069';
    return ar
        ? 'لو $a هو الإيميل اللي على حسابك، ده الإنبوكس اللي فيه الكود.'
        : 'If $a is the address on your account, that is the inbox the code went to.';
  }

  /// Arabic counts a thing by how many there are: one, a pair, a few, then the
  /// singular again from eleven up. A bare numeral next to the Latin "s" is
  /// the one thing Arabic copy must never do.
  String _arCount(int n, String one, String two, String few, String many) {
    if (n == 1) return one;
    if (n == 2) return two;
    if (n >= 3 && n <= 10) return '${formatCount(n)} $few';
    return localizeDigits('$n $many');
  }

  String _arSeconds(int n) =>
      _arCount(n, 'ثانية واحدة', 'ثانيتين', 'ثواني', 'ثانية');
  String _arMinutes(int n) =>
      _arCount(n, 'دقيقة واحدة', 'دقيقتين', 'دقايق', 'دقيقة');
  String get resetBack =>
      ar ? 'رجوع للكيبورد' : 'Back to the keypad';

  // ---- The account password reset in a browser ----
  //
  // No code: the mail carries a link, and the app never sees it. The words say
  // what actually happens, and the way out names the screen it goes back to
  // instead of the phone's keypad.
  String get resetPwIntroWeb => ar
      ? 'اكتب إيميل حسابك، وهنبعتلك لينك على نفس الإيميل. افتح اللينك واعمل باسورد جديد.'
      : 'Enter the email on your account and we will send a link to that address. Open it and set a new password.';
  String get resetLinkTitle => ar ? 'بعتنا اللينك' : 'The link is on its way';
  String resetLinkBody(String email) => ar
      ? 'بعتنا لينك لـ $email. افتحه عشان تعمل باسورد جديد، وبعدها ارجع سجّل دخول.'
      : 'We sent a link to $email. Open it to set a new password, then come back and sign in.';
  String get resetClose => ar ? 'رجوع لتسجيل الدخول' : 'Back to sign in';
  String get resetBadEmail => ar
      ? 'اكتب إيميل صحيح.'
      : 'Enter a valid email address.';
  String get authEmailNeeded => ar ? 'اكتب الإيميل.' : 'Enter your email.';
  String get showPassword => ar ? 'إظهار الباسورد' : 'Show password';
  String get hidePassword => ar ? 'إخفاء الباسورد' : 'Hide password';
  String get authPwNeeded => ar ? 'اكتب الباسورد.' : 'Enter your password.';
  String get resetTitle => ar ? 'اعمل رقم سري جديد' : 'Set a new passcode';
  String get resetIntro => ar
      ? 'اكتب إيميل حسابك، وهنبعت كود ٦ أرقام على نفس الإيميل اللي على الحساب.'
      : 'Enter the email on your account and we will send a six digit code to the address that account holds.';
  String get resetEmailLabel => ar ? 'إيميل الحساب' : 'Account email';
  String get resetSend => ar ? 'ابعت الكود' : 'Send the code';
  String get resetSendLink => ar ? 'ابعت اللينك' : 'Send the link';
  String get resetSentWhere => ar
      ? 'الكود بيروح على الإيميل اللي على حسابك، مش على أي إيميل بيتكتب هنا. بص في الإنبوكس والسبام.'
      : 'The code goes to the address on your account, not to one typed here. Check that inbox and spam.';
  String get resetCodeLabel => ar ? 'الكود (٦ أرقام)' : 'The 6-digit code';
  String get resetCheck => ar ? 'تأكد من الكود' : 'Check the code';

  /// The code's own life. Arabic says the minutes in words rather than as a
  /// clock, because "8:00" with no word after it does not read as a duration
  /// there; the last minute counts in seconds.
  String resetCodeLeft(int seconds) {
    final int m = seconds ~/ 60;
    if (ar) {
      return m > 0
          ? 'فاضل للكود ${_arMinutes(m)}'
          : 'فاضل للكود ${_arSeconds(seconds)}';
    }
    return m > 0
        ? 'The code has $m:${(seconds % 60).toString().padLeft(2, '0')} left'
        : 'The code has ${seconds}s left';
  }

  String get resetResend => ar ? 'اطلب كود تاني' : 'Ask for another code';
  String resetResendIn(int seconds) => localizeDigits(
    localizeDigits(
      ar
          ? 'كود تاني بعد ${_arSeconds(seconds)}'
          : 'Another code in ${seconds}s',
    ),
  );
  String get resetNothingYet => ar
      ? 'لو مفيش حاجة وصلت في دقيقتين، اطلب كود تاني.'
      : 'If nothing has come in a couple of minutes, ask for another one.';
  String resetWrong(int left) => localizeDigits(
    ar
        ? 'الكود غلط. فاضل ${left < 0 ? 0 : left} محاولات.'
        : 'Wrong code. ${left < 0 ? 0 : left} tries left.',
  );
  String get resetExpired => ar
      ? 'الكود ده انتهى. اطلب واحد تاني.'
      : 'That code has expired. Ask for another one.';
  String resetThrottled(int s) => localizeDigits(
    ar
        ? 'طلبات كتير. جرب تاني بعد ${_arSeconds(s)}.'
        : 'Too many requests. Try again in ${s}s.',
  );
  String resetLocked(int s) => localizeDigits(
    ar
        ? 'أكواد غلط كتير. مقفول لمدة ${_arSeconds(s)}.'
        : 'Too many wrong codes. Locked for ${s}s.',
  );
  String get resetBadFormat =>
      ar ? 'الكود ٦ أرقام.' : 'The code is six digits.';
  String get resetNet => ar
      ? 'مش قادر يوصل للسيرفر. اتأكد من النت وجرب تاني.'
      : 'Could not reach the server. Check the connection and try again.';
  String get resetMailFail => ar
      ? 'تعذر إرسال الإيميل، جرّب تاني بعد شوية.'
      : 'Could not send the email, try again in a bit.';
  String get pickAccount => ar ? 'اختار الحساب' : 'Choose the account';
  String get lockLabel => ar ? 'قفل التطبيق' : 'App lock';
  String get lockOnBody => ar
      ? 'ستة أرقام، والبصمة لو التليفون فيها. بيسأل على طول أول ما التطبيق يخرج من قدام.'
      : 'Six digits, plus the phone fingerprint where it has one. It asks the moment the app leaves the foreground.';
  String get lockOffBody => ar
      ? 'التطبيق مفتوح لأي حد شايل التليفون. اقفله برقم سري من هنا.'
      : 'Anyone holding this phone can open the app. Lock it with a passcode here.';
  String get lockTurnOn => ar ? 'شغّل قفل التطبيق' : 'Turn on app lock';
  String get lockTurnOff =>
      ar ? 'اقفل التطبيق (شيل القفل)' : 'Turn app lock off';
  String get lockChange => ar ? 'غيّر الرقم السري' : 'Change passcode';
  String get lockBioRow => ar ? 'البصمة أو الوش' : 'Fingerprint or face';
  String get lockSetTitle => ar ? 'اختار رقم سري' : 'Choose a passcode';
  String get lockSetBody => ar
      ? 'ستة أرقام. ده الطريق الوحيد للتطبيق على التليفون ده، ومحدش يقدر يرجعه لك لو نسيته.'
      : 'Six digits. It is the only way into the app on this phone, and nobody can restore it if you forget it.';
  String get lockCurrent => ar ? 'الرقم الحالي' : 'Current passcode';
  String get lockNew => ar ? 'الرقم الجديد' : 'New passcode';
  String get lockAgain => ar ? 'الرقم تاني' : 'New passcode again';
  String get lockSave => ar ? 'حفظ' : 'Save';
  String get lockNeedsSix =>
      ar ? 'الرقم لازم 6 أرقام.' : 'The passcode is six digits.';
  String get lockMismatch =>
      ar ? 'الرقمين مش زي بعض.' : 'The two passcodes do not match.';

  /// The second entry, on the same screen as the first.
  String get lockConfirmTitle => ar ? 'اكتبه تاني' : 'Enter it again';
  String get lockConfirmBody => ar
      ? 'نفس الستة أرقام مرة كمان، عشان نتأكد إنك حفظتهم.'
      : 'The same six digits once more, so we know they are the ones you meant.';
  String get lockConfirmNote => ar ? 'اكتب الرقم تاني' : 'Type it again';
  String get lockCurrentBody =>
      ar ? 'اكتب رقمك الحالي الأول.' : 'Enter your current passcode first.';
  String get lockDigitsNote => ar
      ? 'ستة أرقام، ومش بتظهر على الشاشة'
      : 'Six digits, and they never appear on the screen';

  /// Offered first when the phone has a fingerprint or face unlock.
  String get lockBioTap =>
      ar ? 'دوس على البصمة' : 'Tap to use your fingerprint';
  String get lockUsePasscode => ar ? 'استخدم الرقم السري' : 'Use passcode';

  /// After five wrong tries. Says how long in the language he is reading.
  String lockLockout(int seconds) => localizeDigits(
    ar
        ? 'محاولات كتير. جرب تاني بعد $seconds ثانية.'
        : 'Too many tries. Try again in ${seconds}s.',
  );

  // ---- Guest mode ----
  String get accountLoadFailed => ar
      ? 'الحساب مردّش ببياناتك، فالتطبيق مش هيفتح على أرقام مش بتاعتك.'
      : 'Your account did not answer with your data, so the app will not open on numbers that are not yours.';
  String get tryAgain => ar ? 'جرب تاني' : 'Try again';
  String get guestStaysOnPhone => ar
      ? 'اللي دخلته في وضع الضيف بيفضل على التليفون ده، ومش هيظهر في الحساب.'
      : 'What you entered as a guest stays on this phone and will not appear in the account.';
  String get dailySpend => ar ? 'المصروف اليومي' : 'Daily spend';
  String get dailyIncome => ar ? 'الدخل اليومي' : 'Daily income';
  String overDays(int n) {
    if (ar) {
      if (n == 1) return 'على يوم واحد';
      if (n == 2) return 'على يومين';
      if (n >= 3 && n <= 10) return 'على $n أيام';
      return localizeDigits('على $n يوم');
    }
    return localizeDigits(n == 1 ? 'over 1 day' : 'over $n days');
  }

  String get orLabel => ar ? 'أو' : 'or';
  String get guestEnter => ar ? 'كمل كضيف' : 'Continue as guest';
  String get guestEnterBody => ar
      ? 'من غير حساب. مفيش حاجة بتتبعت للسيرفر، وكل اللي بتدخله بيفضل على التليفون ده. '
            'والصور كمان بتتحفظ على التليفون بس ومش بتتزامن — عايزها على السيرفر؟ اعمل حساب.'
      : 'No account. Nothing is sent to the server, and everything you enter stays on this phone. '
            'Pictures are kept on this phone only and are not synced - an account keeps them on the server.';
  String get guestBadge =>
      ar ? 'ضيف · الجهاز ده بس' : 'Guest · this phone only';
  String get guestChoiceTitle =>
      ar ? 'عندك حركات من وضع الضيف' : 'You have entries from guest mode';
  String guestChoiceBody(int n) {
    final String made;
    if (ar) {
      if (n == 1) {
        made = 'حركة واحدة';
      } else if (n == 2) {
        made = 'حركتين';
      } else if (n >= 3 && n <= 10) {
        made = '$n حركات';
      } else {
        made = '$n حركة';
      }
      return localizeDigits(
        'عملت $made وإنت مش داخل بحساب. تحب تحتفظ بيهم وتنقلهم على حسابك، ولا تبدأ نضيف بحسابك بس؟',
      );
    }
    made = n == 1 ? '1 entry' : '$n entries';
    return localizeDigits(
      'You made $made without signing in. Keep them and move them to your account, or start clean with your account only?',
    );
  }

  // ---- Trial mode (no account, this device only) ----
  //
  // The app calls it a trial everywhere the person can see it. The data path
  // behind it is still the guest path, which is why the keys say guest.
  String get trialEnter =>
      ar ? 'جرّب من غير حساب' : 'Try without an account';
  String get trialEnterNote => ar
      ? 'من غير تسجيل. اللي بتضيفه بيفضل على الجهاز ده.'
      : 'No sign-up. What you add stays on this device.';
  String get trialBadge =>
      ar ? 'تجربة · البيانات على الجهاز ده بس' : 'Trial · saved on this device only';
  String get trialCreateAccount => ar ? 'أنشئ حساب' : 'Create account';
  String get trialTitle => ar ? 'إنت في وضع التجربة' : 'You are in trial mode';
  String get trialBody => ar
      ? 'كل اللي بتضيفه بيتحفظ على الجهاز ده بس. لسه مفيش حساب، ومفيش حاجة بتتبعت للسيرفر.'
      : 'Everything you add is stored on this device only. There is no account yet, and nothing is sent to a server.';
  String get trialRowDevice =>
      ar ? 'مفيش حاجة بتطلع من الجهاز ده' : 'Nothing leaves this device';
  String get trialRowDeviceBody => ar
      ? 'مفيش حساب، ولا نسخة على السيرفر، ولا باك أب. لو مسحت التطبيق أو بيانات المتصفح، بيتمسح كله.'
      : 'No account, no server copy, no backup. Delete the app or clear the browser and it is gone.';
  String get trialRowServer =>
      ar ? 'المساعد وقراءة الفاتورة مقفولين' : 'Assistant and receipt scan are off';
  String get trialRowServerBody => ar
      ? 'الاتنين بيبعتوا بياناتك للسيرفر. بيرجعوا أول ما تعمل حساب.'
      : 'Both send your data to a server. They come back the moment you create an account.';
  String get trialDelete => ar ? 'امسح بيانات التجربة' : 'Delete trial data';
  String get trialDeleteBody => ar
      ? 'بيمسح كل اللي ضفته ويرجعك لشاشة الدخول.'
      : 'Wipes everything you added and goes back to sign in.';
  String get trialKeepAndCreate => ar
      ? 'أنشئ حساب واحفظ اللي عملته'
      : 'Create an account and keep what I made';
  String get trialNotNow => ar ? 'مش دلوقتي' : 'Not now';
  String get trialAssistantTitle =>
      ar ? 'المساعد محتاج حساب' : 'The assistant needs an account';
  String get trialAssistantBody => ar
      ? 'بيقرا فلوسك من السيرفر، فمقفول وإنت في وضع التجربة. مفيش حاجة بتطلع من الجهاز ده غير لما تعمل حساب.'
      : 'It reads your money from the server, so it stays off while you are in trial. Nothing leaves this device until you create an account.';
  String get trialReceiptRow =>
      ar ? 'ونفس الكلام على صورة الفاتورة' : 'Same for receipt photos';
  String get trialReceiptRowBody => ar
      ? 'قراءة الفاتورة بتشتغل على السيرفر برضه. تقدر تسجل حركة بإيدك أو بصوتك.'
      : 'The scan runs on a server too. You can still add an entry by hand or by voice.';
  String get trialKeepTitle => ar ? 'تحتفظ باللي عملته؟' : 'Keep what you made?';
  String trialKeepBody(int entries, int accounts, int bills) {
    final String e = ar
        ? (entries == 1 ? 'حركة واحدة' : '$entries حركة')
        : (entries == 1 ? '1 entry' : '$entries entries');
    final String a = ar
        ? (accounts == 1 ? 'حساب واحد' : '$accounts حسابات')
        : (accounts == 1 ? '1 account' : '$accounts accounts');
    final String b = ar
        ? (bills == 1 ? 'فاتورة واحدة' : '$bills فواتير')
        : (bills == 1 ? '1 bill' : '$bills bills');
    final String made = ar ? '$e و$a و$b' : '$e, $a and $b';
    return localizeDigits(
      ar
          ? 'ضفت $made وإنت بتجرب. تحب تحتفظ بيهم في حسابك الجديد؟'
          : 'You added $made while trying Moneyday. Keep them in your new account?',
    );
  }

  String get trialKeepYes => ar ? 'احتفظ بيهم' : 'Keep it';
  String get trialKeepYesBody => ar
      ? 'بيترفعوا مرة واحدة على حسابك الجديد، وبعدها نسخة الجهاز بتتشال.'
      : 'Uploads once into your new account, then deletes the copy on this device.';
  String get trialKeepNo => ar ? 'ابدأ نضيف' : 'Start clean';
  String get trialKeepNoBody => ar
      ? 'حسابك الجديد يبدأ فاضي، وبيانات التجربة بتتشال.'
      : 'Your new account starts empty and the trial data is deleted.';

  String get guestKeep => ar
      ? 'احتفظ بيهم وانقلهم على حسابي'
      : 'Keep them and move them to my account';
  String get guestClean => ar ? 'ابدأ نضيف' : 'Start clean';
  String get guestCleanNote => ar
      ? 'لو بدأت نضيف، اللي دخلته في وضع الضيف بيتشال من التليفون.'
      : 'Starting clean removes what you entered in guest mode from this phone.';
  String guestPending(int n) {
    if (ar) {
      if (n == 1) return 'حركة واحدة من وضع الضيف لسه على الجهاز';
      if (n == 2) return 'حركتين من وضع الضيف لسه على الجهاز';
      if (n >= 3 && n <= 10) return '$n حركات من وضع الضيف لسه على الجهاز';
      return localizeDigits('$n حركة من وضع الضيف لسه على الجهاز');
    }
    return n == 1
        ? '1 guest entry is still on this phone'
        : '$n guest entries are still on this phone';
  }

  String get importLabel => ar ? 'انقلهم' : 'Import';
  String get dismissLabel => ar ? 'شيل الإشعار' : 'Dismiss';
  String get importExplain => ar
      ? 'هينقلهم للحساب اللي انت داخل بيه على الجهاز ده، ومن غير ما يكرر حاجة موجودة.'
      : 'Moves them into the account you are signed into on this phone, without repeating anything already there.';
  String importedCount(int n) => localizeDigits(
    ar
        ? (n == 0
              ? 'مفيش جديد اتنقل'
              : (n == 1 ? 'اتنقلت حركة واحدة' : 'اتنقلوا $n حركات'))
        : (n == 0
              ? 'Nothing new to move'
              : (n == 1 ? 'Moved 1 entry' : 'Moved $n entries')),
  );
  String unattributedCount(int n) => localizeDigits(
    ar
        ? '$n حركة محتاجة حساب مش موجود هنا'
        : (n == 1
              ? '1 entry needs an account that is not here'
              : '$n entries need an account that is not here'),
  );
  String get verifiedLabel => ar ? 'موثّق' : 'Verified';
  String get notVerifiedLabel => ar ? 'مش موثّق' : 'Not verified';
  String get emailLabel => ar ? 'البريد الإلكتروني' : 'Email';
  String get emailHint => 'name@example.com';
  String get sendCode => ar ? 'ابعت رمز' : 'Send code';
  String get confirmCode => ar ? 'أكد الرمز' : 'Confirm code';
  String get codeLabel => ar ? 'الرمز' : 'Code';
  String get codeSentTo => ar ? 'الرمز اتبعت لـ' : 'Code sent to';
  String get cannotReach => ar
      ? 'مش قادر يوصل للسيرفر لسه. مفيش حاجة اتبعتت.'
      : 'Cannot reach the server yet. Nothing was sent.';

  // ---- Verifying the email on a new account ----
  String get verifyTitle => ar ? 'أكد إيميلك' : 'Verify your email';
  String get verifySub => ar
      ? 'عشان تقدر ترجع حسابك لو نسيت الباسورد، وتاخد علامة التوثيق. ده الإيميل اللي على الحساب.'
      : 'So you can get back into the account if you forget the password, and for the verified badge. This is the address on the account.';
  String get verifyLater => ar ? 'هعمله بعدين' : 'Do it later';
  String get verifyResend => ar ? 'ابعت رمز تاني' : 'Send another code';
  String get verifyRefusedTitle => ar ? 'السيرفر رفض' : 'The server refused';
  String get factsLabel => ar ? 'على الجهاز ده' : 'On this device';
  String get sinceLabel => ar ? 'من' : 'Since';
  String get entriesLabel => ar ? 'الحركات' : 'Entries';
  String get dataLabel => ar ? 'بياناتك' : 'Your data';
  String get usageLabel => ar ? 'استعمالك' : 'Your rhythm';
  String get daysRecorded => ar ? 'يوم مسجل' : 'days recorded';
  String get longestRun => ar ? 'أطول سلسلة' : 'Longest run';
  String get firstEntry => ar ? 'أول حركة' : 'First entry';
  String get lastEntry => ar ? 'آخر حركة' : 'Last entry';
  String get daysShort => ar ? 'يوم' : 'days';

  /// One is يوم, two is يومان, three to ten take أيام, eleven and up go back to
  /// the singular. English just pluralises.
  String daysCount(int n) {
    if (!ar) return n == 1 ? '1 day' : '$n days';
    if (n == 1) return 'يوم واحد';
    if (n == 2) return 'يومان';
    final int rest = n % 100;
    return localizeDigits(rest >= 3 && rest <= 10 ? '$n أيام' : '$n يوم');
  }

  String get todayLabel => ar ? 'النهاردة' : 'today';
  String get comingNext => ar ? 'جاي بعد كده' : 'Coming next';
  String get comingBody => ar
      ? 'التصنيفات والاستيراد هيعيشوا هنا. مش هتلاقي صف قبل ما يشتغل.'
      : 'Categories and import will live here. No row appears until it works.';
  String get timeLabel => ar ? 'الوقت' : 'Time';
  String get tapAmount => ar
      ? 'دوس على المبلغ تفتح الآلة الحاسبة'
      : 'Tap the amount for the keypad';
  String get noteLabel => ar ? 'ملاحظة' : 'Note';
  String get notePlaceholder => ar ? 'اختياري' : 'Optional';
  String get incomeType => ar ? 'دخل' : 'Income';
  String get transferType => ar ? 'تحويل' : 'Transfer';
  String get errDate => ar ? 'اختار التاريخ.' : 'Pick a date.';
  String get errAccount => ar ? 'اختار حساب الأول.' : 'Pick an account first.';

  /// On a row whose write the server has not taken yet. It is not a warning
  /// about his money, it is the truth about the save.
  String get pendingSend =>
      ar ? 'لسه ما وصلش للسيرفر' : 'not on the server yet';

  /// No balance: the movement is refused and the sentence names the account and
  /// what is actually in it. A generic refusal would leave him guessing which
  /// account, and how short he was.
  String noBalance(String account, String amount, String currency) =>
      localizeDigits(
        ar
            ? 'مفيش رصيد كفاية في $account. المتاح $amount $currency.'
            : 'Not enough in $account. It holds $amount $currency.',
      );

  /// An account with nothing in it: he sets the balance first, then records
  /// against it. His own order, in his own words.
  String setBalanceFirst(String account) => localizeDigits(
    ar
        ? 'حدد رصيد $account الأول، وبعدين سجل الحركة.'
        : 'Set the balance of $account first, then record the movement.',
  );

  /// A card at its limit. A card's balance is a debt, so the sentence is about
  /// the credit left, not about a balance.
  String noCreditLeft(String card, String left, String currency) =>
      localizeDigits(
        ar
            ? 'الكارت $card وصل لحد الكريدت. الفاضي $left $currency.'
            : '$card is at its credit limit. $left $currency left.',
      );

  /// A card made before limits existed. Asking for the limit is the only
  /// honest sentence: there is no credit figure to compare against.
  String setCardLimit(String card) => localizeDigits(
    ar
        ? 'حدد حد الكريدت لكارت $card الأول.'
        : 'Set the credit limit on $card first.',
  );

  /// A bank message that took the account under. The message is real money that
  /// already moved, so it is recorded and the ledger is what is wrong: usually a
  /// movement before it was never written.
  String accountNowShort(
    String account,
    String amount,
    String currency,
  ) => localizeDigits(
    ar
        ? 'الحساب $account بقى ناقص $amount $currency بعد الرسالة. غالباً فيه حركة قبليها مش متسجلة.'
        : '$account is now $amount $currency short after this message. A movement before it is probably missing.',
  );

  /// The save did not reach the account, and the screen stays open so nothing
  /// reads as saved when it is not. It never says the row was saved anywhere:
  /// there is no copy of his money on the phone that counts.
  String get notSentYet => ar
      ? 'مش اتحفظ — مقدرناش نوصل للسيرفر. جرّب تاني.'
      : 'Not saved - the server could not be reached. Try again.';

  /// The account answered and said no. The sentence under it is the database's
  /// own, with the table it named.
  String get serverRefused => ar
      ? 'السيرفر رفض الحركة.'
      : 'The server refused this movement.';
  String get errSameAccount =>
      ar ? 'اختار حسابين مختلفين.' : 'Pick two different accounts.';

  String get totalAcross => ar ? 'إجمالي كل الحسابات' : 'Total across accounts';
  String get accountsHint => ar
      ? 'الرصيد الافتتاحي زائد كل اللي بتسجله بيدي الرصيد الحالي.'
      : 'Opening balance plus everything you log gives the current balance.';
  String get openingBalance => ar ? 'الرصيد الافتتاحي' : 'Opening balance';
  String get addAccount => ar ? 'أضف حساب' : 'Add account';
  String get autoSwitchWaitsPermission => ar
      ? 'المفتاح ده بيتفتح لما تسمح للتطبيق يقرأ رسايل البنك.'
      : 'This switch turns on once you allow the app to read your bank messages.';
  String get autoNeedsPermissionFirst => ar
      ? 'القراءة محتاجة إذن رسايل البنك الأول.'
      : 'Reading needs the bank-message permission first.';
  String get currentBalance => ar ? 'الرصيد الحالي' : 'Current balance';
  String get balanceIsToday => ar
      ? 'ده رصيد النهارده، مش رصيد الشهر اللي بتشوفه.'
      : 'This is today\'s balance, not the balance of the month you are viewing.';
  String get transferNeedsSecond => ar
      ? 'التحويل محتاج حساب تاني. ضيف حساب الأول وبعدين حوّل بينهم.'
      : 'A transfer needs a second account. Add one first, then move money between them.';

  /// An entry carries a number, not a currency: the account's currency is what
  /// makes it pounds or dollars. Changing it once entries exist would relabel
  /// every one of them.
  /// A bill is paid from an account in its own currency. Saying which one is
  /// the whole point: the alternative is writing a pound figure into a dollar
  /// balance.
  String payCurrencyMismatch(String currency) => localizeDigits(
    ar
        ? 'الفاتورة بتتدفع من حساب بنفس عملتها ($currency).'
        : 'A bill is paid from an account in its own currency ($currency).',
  );

  /// A bill is filed against an account. With none at all, the picker says so
  /// instead of opening blank.
  String get billNeedsAccount => ar
      ? 'الفاتورة بتتسجل على حساب. ضيف حساب الأول.'
      : 'A bill is filed against an account. Add one first.';

  /// A bill whose currency no account holds: the picker names the currency and
  /// what the rule is, instead of opening empty.
  String billPayNoAccount(String currency) => localizeDigits(
    ar
        ? 'مفيش عندك حساب بـ $currency، والفاتورة بتتدفع من حساب بنفس عملتها.'
        : 'You have no account in $currency, and a bill is paid from an account in its own currency.',
  );

  /// Spending in another currency, said in words rather than left out.
  /// The budget screen counts one currency. Money spent in another one under
  /// a budgeted category is named here, never folded in and never dropped.
  String budgetOtherCurrency(String figures) => localizeDigits(
    ar
        ? 'فيه كمان $figures اتصرفوا الشهر ده في فئات ليها ميزانية، ومش محسوبين فيها.'
        : 'Another $figures was spent this month in budgeted categories, and is not counted in the budget.',
  );

  /// The bills total counts one currency. Bills filed against an account in
  /// another one are named here, never added to it and never dropped.
  String billsOtherCurrency(String figures) => localizeDigits(
    ar
        ? 'فيه كمان $figures فواتير بعملة تانية، ومش محسوبين في الإجمالي.'
        : 'Another $figures of bills is in another currency, and is not counted in the total.',
  );

  String plusSpent(String figure) =>
      localizeDigits(ar ? 'وكمان $figure' : 'plus $figure');

  String currencyLocked(String currency) => localizeDigits(
    ar
        ? 'الحساب ده فيه حركات، فعمولته ثابتة. حركاته كلها بـ $currency.'
        : 'This account has entries, so its currency stays as it is. They are all in $currency.',
  );

  /// A transfer moves a number from one account to another and has no rate, so
  /// both ends have to hold the same currency. Saying it is the whole point:
  /// the alternative is moving 200 pounds into a dollar account as 200 dollars.
  String transferSameCurrency(String currency) => localizeDigits(
    ar
        ? 'التحويل بيفضل في نفس العملة، ومفيش عندك حساب تاني بـ $currency.'
        : 'A transfer stays in one currency, and you have no other account in $currency.',
  );

  /// A transfer between two accounts in different currencies. The picker
  /// already hides those accounts; this is the refusal behind it, because a
  /// number never crosses a currency boundary unconverted and there is no rate
  /// here to convert it with.
  String transferCurrencyMismatch(String from, String to) => localizeDigits(
    ar
        ? 'التحويل لازم يكون بنفس العملة: الحساب ده $from والحساب التاني $to.'
        : 'A transfer has to stay in one currency: this account is $from and the other is $to.',
  );

  /// When a bill starts and when it stops. A rent or a subscription has no end;
  /// a loan or an installment plan runs a set number of months and then stops.
  String get startsLabel => ar ? 'يبدأ' : 'Starts';
  String get endsLabel => ar ? 'ينتهي' : 'Ends';
  String get endsNever => ar ? 'مفيش نهاية' : 'No end';

  /// A bill made before starts existed has no first period: it has always been
  /// there, and it stays that way until he gives it one.
  String get startsAlways => ar ? 'من الأول' : 'Since always';
  String get endsAfter => ar ? 'بعد شهور' : 'After months';
  String get endsOn => ar ? 'في تاريخ' : 'On a date';
  String get monthsUnit => ar ? 'شهر' : 'months';
  String billMonths(int n) => localizeDigits(
    ar
        ? (n == 1 ? 'شهر واحد' : (n == 2 ? 'شهرين' : '$n شهور'))
        : (n == 1 ? '1 month' : '$n months'),
  );

  /// The first run on an empty account: Home said nothing about what to do,
  /// so the only way to make the first account was to find the Accounts tab.
  String get noAccountsTitle => ar ? 'لسه مفيش حسابات' : 'No accounts yet';
  String get noAccountsBody => ar
      ? 'ضيف الكاش اللي في جيبك أو حساب بنك، وبعدها الأرقام هنا هتبقى ليها معنى.'
      : 'Add the cash in your pocket or a bank account, and the numbers here start to mean something.';
  String get editAccount => ar ? 'عدّل الحساب' : 'Edit account';
  String get accountName => ar ? 'الاسم' : 'Name';
  String get accountKind => ar ? 'النوع' : 'Type';
  String get accountNamePlaceholder =>
      ar ? 'كاش، CIB، فودافون كاش' : 'Cash, CIB, Vodafone Cash';
  String get noAccounts => ar ? 'لسه مفيش حسابات.' : 'No accounts yet.';
  String get errAccountName =>
      ar ? 'اكتب اسم للحساب.' : 'Give the account a name.';
  String get kindCash => ar ? 'كاش' : 'Cash';
  // The user asked for حساب بنكي here rather than the bundle's حساب بنك.
  String get kindBank => ar ? 'حساب بنكي' : 'Bank account';
  String get kindWallet => ar ? 'محفظة إلكترونية' : 'Mobile wallet';
  String get kindCard => ar ? 'بطاقة ائتمان' : 'Credit card';

  /// A credit card is a debt, not a balance. These are the numbers it carries
  /// instead: what is left of the limit, what is owed, and when it is due.
  String get cardLimitLabel => ar ? 'حد الكارت' : 'Credit limit';

  /// How long the card gives him to pay. The day he buys counts as day 1, which
  /// is what the hint says, so 55 means 55 days including the day of purchase.
  String get cardDaysLabel => ar ? 'مدة السداد (يوم)' : 'Days to pay';

  /// The last four digits of the account number, which is what the automation
  /// matches an incoming message against. Every kind of account can carry them.
  String get matchKeysLabel =>
      ar ? 'أسماء تتعرف بيها الرسايل' : 'How messages name it';
  String get matchKeysHint => ar
      ? 'آخر 4 أرقام، أو رقم أطول، أو اسم البنك. ضيف اللي بييجي في رسايلك.'
      : 'The last four digits, a longer number, or the bank name. Add whatever your messages print.';
  String get matchKeyAdd => ar ? 'ضيف' : 'Add';

  /// The account end of the same join: an account he added by hand takes a
  /// sender, instead of the sender having to come first.
  /// The name of a repayment on a card. It sits in the title position, where a
  /// merchant name sits on every other row.
  String get cardRepayment => ar ? 'سداد بطاقة' : 'Card repayment';

  String get linkSenderLabel => ar ? 'رسايل من' : 'Messages from';
  String get linkSenderNone =>
      ar ? 'مش مربوط بأي مرسل' : 'No sender linked yet';
  String get linkSenderAction => ar ? 'اربط مرسل' : 'Link a sender';
  String get linkSenderNoMessages =>
      ar ? 'مفيش رسايل على الجهاز تربطها' : 'No messages on the phone to link';
  String get matchKeyPlaceholder =>
      ar ? 'مثال 4821 أو CIB' : 'e.g. 4821 or CIB';
  String get cardDaysHint =>
      ar ? 'يوم الشراء هو اليوم الأول.' : 'The day you buy counts as day 1.';
  String get cardAvailable => ar ? 'المتاح' : 'Available';
  String get cardDue => ar ? 'المستحق' : 'Due';
  String get cardDueNow => ar ? 'مستحق الآن' : 'Due now';

  /// A charge a repayment has cleared. It stays on the screen with this word on
  /// it rather than disappearing, so he can see where the money went.
  String get cardSettled => ar ? 'مسدد' : 'Settled';

  /// The four first-run pages. Each names something the app really does, and
  /// the art beside it is built from the app's own pieces.
  String get onbSkip => ar ? 'تخطي' : 'Skip';
  String get onbNext => ar ? 'التالي' : 'Next';
  String get onbStart => ar ? 'سجّل أول حركة' : 'Add your first entry';
  String get onbTitle1 => ar ? 'كل جنيه له مكان' : 'Every pound has a place';
  String get onbBody1 => ar
      ? 'المتبقي لك هذا الشهر، ومتوسط اليوم، والأيام الباقية — كلها محسوبة من حركاتك.'
      : 'What is left to spend this month, the daily average and the days left, all worked out from what you logged.';
  String get onbTitle2 =>
      ar ? 'شهرك يبدأ في اليوم اللي تختاره' : 'Your month starts when you say';
  String get onbBody2 => ar
      ? 'لو مرتبك بييجي يوم 25، خلّي الشهر يبدأ يوم 25. الأسهم تنقلك بين الشهور وكل رقم يتبع الشهر اللي إنت فيه.'
      : 'If your salary lands on the 25th, start the month on the 25th. The arrows move between months and every figure follows the one you are looking at.';
  String get onbTitle3 => ar
      ? 'رسايل بنكك بتتسجل لوحدها'
      : 'Your bank messages write themselves in';
  String get onbBody3 => ar
      ? 'كل رسالة فيها مبلغ تتحول لحركة على الحساب الصح، ورسالة مش مفهومة تستنى لحد ما تعلّمها مرة واحدة.'
      : 'A message with an amount becomes an entry on the right account. One it cannot read waits for you to teach it once.';
  String get onbTitle4 =>
      ar ? 'الكارت دين، مش رصيد' : 'A card is a debt, not a balance';
  String get onbBody4 => ar
      ? 'الكارت بيوريك المستحق وتاريخه والمتاح من الحد، وكل عملية لها تاريخ استحقاقها، والسداد بيتخصم من الأقدم.'
      : 'The card shows what is due and when, and what is left of the limit. Every charge carries its own due date, and a repayment clears the oldest first.';
  String get onbExample => ar ? 'مثال' : 'Example';
  String get onbLeftToSpend => ar ? 'المتبقي للصرف' : 'Left to spend';
  String get onbHeroFoot => ar
      ? 'متوسط يومي 198 ج.م · باقي 15 يوم'
      : 'Daily average 198 EGP · 15 days left';
  String get onbMonthRange =>
      ar ? 'من 25 ديسمبر إلى 24 يناير' : '25 December to 24 January';
  String get onbSms => ar
      ? 'CIB: تم خصم مبلغ 486.50 ج.م من كارت ينتهي بـ 4821 في CARREFOUR'
      : 'CIB: Purchase of EGP 486.50 at CARREFOUR on card ending 4821';
  String get onbEntryTitle => ar ? 'كارفور' : 'Carrefour';
  String get onbEntrySub =>
      ar ? 'بقالة · CIB · 19:40' : 'Groceries · CIB · 19:40';

  /// What is still owed on a charge a repayment only part-paid, so a row never
  /// implies more is due than the header says.
  String cardLeftOn(String amount) =>
      localizeDigits(ar ? 'فاضل $amount' : '$amount left');
  String get cardChargesLabel => ar ? 'المشتريات' : 'Charges';
  String get cardRepaymentsLabel => ar ? 'السداد' : 'Repayments';
  String get recentTransactions => ar ? 'آخر الحركات' : 'Recent transactions';
  String cardDueOn(String date) =>
      localizeDigits(ar ? 'مستحق $date' : 'due $date');
  String cardAvailableOf(String left, String limit) =>
      localizeDigits(ar ? '$left من $limit' : '$left of $limit');

  String get noResults =>
      ar ? 'مفيش حاجة مطابقة للفلتر ده.' : 'Nothing matches this filter.';
  String get noEntries =>
      ar ? 'مفيش حركات في الشهر ده.' : 'No entries in this month.';
  String get noEntriesHint =>
      // The control is a round + at the bottom of the screen; "Add" named
      // nothing he could see.
      ar ? 'دوس + تحت عشان تسجل أول حركة.' : 'Tap + to log your first one.';

  /// Arabic counts the noun by the number: 3 to 10 take the plural, 11 to 99
  /// and 100+ take the singular, and 1 and 2 have their own words.
  // ---- Entries the automation added on its own ----
  String autoAddedTitle(int n) {
    if (ar) {
      if (n == 1) return 'حركة واحدة ضافها الأوتوميشن';
      if (n == 2) return 'حركتين ضافهم الأوتوميشن';
      final int rest = n % 100;
      return rest >= 3 && rest <= 10
          ? '$n حركات ضافها الأوتوميشن'
          : '$n حركة ضافها الأوتوميشن';
    }
    return n == 1
        ? '1 entry the automation added'
        : '$n entries the automation added';
  }

  String get autoAddedBody => ar
      ? 'دي حركات اتكتبت من رسايل البنك لوحدها قبل ما التطبيق يبطّل يعمل كده. امسحهم لو مش بتوعك.'
      : 'These were written from bank messages on their own, before the app stopped doing that. Remove them if they are not yours.';

  String get autoAddedKeep => ar ? 'سيبهم' : 'Keep them';

  String get autoAddedRemove => ar ? 'امسحهم' : 'Remove them';

  String autoAddedRemoveTitle(int n) => localizeDigits(
    ar
        ? (n == 1
              ? 'مسح الحركة اللي ضافها الأوتوميشن؟'
              : 'مسح $n حركة ضافها الأوتوميشن؟')
        : (n == 1
              ? 'Remove the entry the automation added?'
              : 'Remove the $n entries the automation added?'),
  );

  String autoAddedRemoveBody(String accounts) => localizeDigits(
    ar
        ? 'هيتشالوا من الحساب كمان، من: $accounts. مفيش رجوع بعد كده.'
        : 'They are removed from the account too, on: $accounts. This cannot be undone.',
  );

  String autoAddedDone(int n) => localizeDigits(
    ar
        ? (n == 1 ? 'اتشالت حركة واحدة' : 'اتشالوا $n حركة')
        : (n == 1 ? '1 entry removed' : '$n entries removed'),
  );

  String entriesCount(int n) {
    if (ar) {
      if (n == 0) return 'لا حركات';
      if (n == 1) return 'حركة واحدة';
      if (n == 2) return 'حركتان';
      final int rest = n % 100;
      return localizeDigits(rest >= 3 && rest <= 10 ? '$n حركات' : '$n حركة');
    }
    return localizeDigits(n == 1 ? '1 entry' : '$n entries');
  }

  // Developer notes, ours rather than the app's: no equivalent in the bundle.
  String get nextBatch =>
      ar ? 'الشاشة دي في الدفعة الجاية' : 'This screen comes in the next batch';
  String get demoNote => ar
      ? 'أرقام تجريبية'
      : 'Demo: sample figures';

  /// Said once, on the launch that removes the sample rows an earlier build
  /// had written into a real account.
  String get demoClearedNote => ar
      ? 'شلت الأرقام التجريبية اللي كانت اتسجلت في حسابك. الحساب بقى فاضي زي ما هو المفروض.'
      : 'The sample numbers an earlier build had written into your account are gone. The account is empty, as it should be.';

  /// Restoring a rescue copy the app wrote before it cleared anything.
  String get restoreLabel => ar ? 'استرجع نسخة' : 'Restore a backup';
  String get restoreTitle =>
      ar ? 'النسخ على التليفون ده' : 'Backups on this phone';
  String get restoreNote => ar
      ? 'دي النسخ اللي التطبيق حفظها قبل ما يمسح أي حاجة. اختار واحدة ترجعها.'
      : 'These are the copies the app saved before it cleared anything. Pick one to bring back.';
  String get restoreNone =>
      ar ? 'مفيش نسخ على التليفون ده.' : 'No backups on this phone.';
  String get restoreDone => ar ? 'النسخة اترجعت.' : 'The backup is back.';
}
