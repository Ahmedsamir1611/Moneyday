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
  String get activity => ar ? 'الحركات' : 'Activity';
  String get analysis => ar ? 'التحليل' : 'Analysis';
  String get bills => ar ? 'الفواتير' : 'Bills';
  String get budgets => ar ? 'الميزانية' : 'Budget';
  String get accounts => ar ? 'الحسابات' : 'Accounts';

  String get leftToSpend => ar ? 'فاضل تصرفه' : 'Left to spend';
  String get leftOver => ar ? 'أكتر من الداخل' : 'Left over';
  String get income => ar ? 'الداخل' : 'Income';
  String get spent => ar ? 'المصروف' : 'Spent';
  String get balance => ar ? 'الرصيد' : 'Balance';
  String get currency => ar ? 'ج.م' : 'EGP';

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
  String get noGoals => ar ? 'لسه مفيش أهداف. المبلغ المطلوب واللي اتحوش كفاية.' : 'No goals yet. A target and what you have saved is enough.';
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
  String daysLeft(int n) => ar ? '$n يوم فاضل' : '$n days left';

  // Analysis, from the app's own dictionary (anFlow, anNet, anSavings...).
  String get anRange => ar ? 'المدة' : 'Range';
  String get anFlow => ar ? 'الداخل والخارج' : 'Money in and out';
  String get anNet => ar ? 'الصافي' : 'Net';
  String get anSavings => ar ? 'نسبة التوفير' : 'Savings rate';
  String get anOfIncome => ar ? 'من الدخل' : 'of income';
  String get anByCategory => ar ? 'فلوسك رايحة فين' : 'Where it goes';
  String get anCompare => ar ? 'شهر بشهر' : 'Month by month';
  String get anTrends => ar ? 'اتجاه التصنيفات' : 'Category trends';
  String get anAvgDay => ar ? 'في اليوم' : 'A day';
  String get anAvgMonth => ar ? 'في الشهر' : 'A month';
  String get anMonthsShort => ar ? 'شهور' : 'months';
  String get anByCategoryIncome => ar ? 'الداخل حسب التصنيف' : 'Income by category';
  String get anByAccount => ar ? 'حسب الحساب' : 'By account';
  String get anByAccountIncome => ar ? 'الداخل حسب الحساب' : 'Income by account';
  String get anOfSpend => ar ? 'من المصاريف' : 'of spend';
  String get anTrendsIncome => ar ? 'اتجاه الدخل' : 'Income trends';
  String get anBiggest => ar ? 'أكبر الحركات' : 'Biggest entries';
  String get anEmpty => ar ? 'مفيش حركات في المدة دي. زوّد شوية والرسومات هتتعبى.' : 'No entries in this range yet. Add a few and the charts fill in.';
  String get monthWord => ar ? 'الشهر' : 'month';
  String get noChange => ar ? 'زي الشهر اللي فات' : 'Same as last month';

  String rangeLabel(int months) => months == 1 ? '1 $monthWord' : '$months $anMonthsShort';

  // Home's Insights and Coming up, from the same dictionary (insights,
  // biggest, vsLast, daily, comingUp, nothingDue, dueLabel, dueToday, paid).
  String get insights => ar ? 'ملاحظات' : 'Insights';
  String get biggest => ar ? 'أكبر تصنيف' : 'Biggest category';
  String get vsLast => ar ? 'مقارنة بالشهر اللي فات' : 'vs last month';
  String get lastMonthNote => ar ? 'كان' : 'was';
  String get comingUp => ar ? 'جاي في الطريق' : 'Coming up';
  String get nothingDue => ar ? 'مفيش حاجة مستحقة في الأسبوعين الجايين.' : 'Nothing due in the next two weeks.';
  String get dueLabel => ar ? 'مستحق' : 'Due';
  String get dueToday => ar ? 'مستحق النهاردة' : 'Due today';
  String get paid => ar ? 'مدفوع' : 'Paid';
  String get billsTitle => ar ? 'الفواتير والاشتراكات' : 'Bills and subscriptions';
  String get billsHint => ar ? 'إنت اللي بتضيفها بنفسك. مفيش حاجة بتتقرأ من بنك.' : 'You add these yourself. Nothing is detected from a bank.';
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
  String get errCategory => ar ? 'اختار تصنيف الأول' : 'Choose a category first';

  String get overdue => ar ? 'متأخرة' : 'Overdue';
  String get budgetsHint => ar ? 'ميزانية كل تصنيف بتفضل شغالة في كل الشهور لحد ما تغيرها.' : 'A budget per category carries to every month until you change it.';
  String get noBudget => ar ? 'مفيش ميزانية' : 'No budget';
  String get budgeted => ar ? 'الميزانية' : 'Budgeted';
  String get noLimit => ar ? 'مفيش حد متحدد' : 'No limit set';
  String get overBy => ar ? 'زيادة' : 'Over by';
  String get closeToLimit => ar ? 'قربت من الحد' : 'Close to the limit';
  String get atLimit => ar ? 'واصل للحد' : 'Right at the limit';
  String get leftInCat => ar ? 'فاضل' : 'left';
  String get saveBudgets => ar ? 'احفظ الميزانية' : 'Save budgets';
  String get editBudgets => ar ? 'عدّل' : 'Edit';
  String get budgetSearch => ar ? 'دوّر على تصنيف' : 'Find a category';
  String get addBill => ar ? 'أضف فاتورة' : 'Add bill';
  String get editBill => ar ? 'عدّل الفاتورة' : 'Edit bill';
  String get billName => ar ? 'الاسم' : 'Name';
  String get billNamePlaceholder => ar ? 'إيجار، إنترنت، نتفليكس' : 'Rent, internet, Netflix';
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
  String get confirmDeleteBill => ar ? 'تمسح الفاتورة دي؟' : 'Delete this bill?';
  String get keep => ar ? 'سيبها' : 'Keep';
  String get errName => ar ? 'اكتب اسم الفاتورة.' : 'Give the bill a name.';
  String get errAmount => ar ? 'اكتب مبلغ صحيح.' : 'Enter an amount.';
  String get noBills => ar ? 'لسه مفيش فواتير. ضيف الإيجار أو الإنترنت أو اشتراك عشان تشوف اللي جاي.' : 'No bills yet. Add rent, internet or a subscription to see what is coming.';

  String get addEntry => ar ? 'أضف حركة' : 'Add entry';
  String get addTitle => ar ? 'حركة جديدة' : 'New entry';
  String get editTitle => ar ? 'عدّل الحركة' : 'Edit entry';
  String get transferTitle => ar ? 'تحويل' : 'Transfer';
  String get confirmDeleteEntry => ar ? 'تمسح الحركة دي؟' : 'Delete this entry?';
  String get deletedToast => ar ? 'اتمسحت' : 'Deleted';
  String get typeLabel => ar ? 'النوع' : 'Type';
  String get category => ar ? 'التصنيف' : 'Category';
  String get fromAccount => ar ? 'من' : 'From';
  String get toAccount => ar ? 'إلى' : 'To';
  String get dateLabel => ar ? 'التاريخ' : 'Date';
  String get merchantLabel => ar ? 'المحل / المكان' : 'Merchant';
  String get merchantHint => ar ? 'اسم المحل أو المكان' : 'Store or merchant name';
  String get descriptionLabel => ar ? 'الوصف' : 'Note';
  String get descriptionHint => ar ? 'ده كان لإيه؟' : 'What was this for?';
  // He rejected the transliteration: the word stays Latin in Arabic.
  String get tagsLabel => 'Tags';
  String get tagHint => ar ? 'ضيف Tags' : 'Add a tag';

  // One subtitle per tab, under the tab's own name in the header.
  String get subBills => ar ? 'فواتير واشتراكات انت ضفتها.' : 'Bills and subscriptions you added.';
  String get subBudgets => ar ? 'حدود حددتها لكل تصنيف.' : 'Limits you set for each category.';
  String get subAccounts => ar ? 'كل حساب فيه كام.' : 'What each account holds.';

  // Settings. The two lines the web app wrote about a browser copy and an
  // account sync are rewritten to what is true: this device, and nothing else.
  String get optionsTitle => ar ? 'الإعدادات' : 'Settings';
  String get appearanceLabel => ar ? 'المظهر' : 'Appearance';

  /// Above the accent swatches: says what the row does, not what it is called.
  String get accentLabel => ar ? 'لون التطبيق' : 'Accent colour';

  /// The account panel once a session exists: what it reads and what it does
  /// not do.
  String get accountReadOnly => ar ? 'متوصل. بيقرا من حسابك، ومش بيكتب فيه.' : 'Connected. Reading from your account, writing nothing.';
  String get accountUnverified => ar ? 'متوصل، بس الإيميل لسه مش متأكد.' : 'Connected, but the email is not verified yet.';
  String get reloadLabel => ar ? 'اقرا تاني' : 'Read again';

  /// The dialog that follows a CSV save. It says saved only after the file is
  /// actually on the device; a browser hand-off says so instead.
  String get csvSavedTitle => ar ? 'الملف اتحفظ' : 'File saved';
  String get csvHandedTitle => ar ? 'الملف نزل في المتصفح' : 'File handed to your browser';
  String get csvCouldNotSave => ar ? 'مقدرتش أحفظ الملف' : 'Could not save the file';
  String get csvSavedBody => ar ? 'تقدر تبعته أو تفتحه من هنا.' : 'You can share it or open it from here.';
  String get csvFailedBody => ar ? 'المساحة على الجهاز مش كفاية أو الملف مقفول.' : 'The device storage refused the file.';
  String get shareLabel => ar ? 'شارك' : 'Share';
  String get openFileLabel => ar ? 'افتح الملف' : 'Open file';
  String get csvShared => ar ? 'اتشارك' : 'Shared';
  String get csvNotShared => ar ? 'مشاركة اتلغت' : 'Not shared';
  String get csvUnavailable => ar ? 'مقدرتش' : 'Could not';

  // ---- Reminders ----
  String get remindersLabel => ar ? 'التنبيهات' : 'Reminders';
  String get remindersOn => ar ? 'التنبيهات شغالة' : 'Reminders are on';
  String get remindersOff => ar ? 'التنبيهات مقفولة' : 'Reminders are off';
  String get remindersOffBody => ar ? 'من غير إذن التنبيهات مش هقدر أفكّرك.' : 'Without permission I cannot remind you.';
  String get remindersEnable => ar ? 'شغّلها' : 'Turn on';
  String get remindersRearm => ar ? 'ظبّطها تاني' : 'Re-arm';
  String remindersNext(String when) => ar ? 'الجاي $when' : 'Next $when';
  String get remindersToastOn => ar ? 'التنبيهات اتظبطت' : 'Reminders are set';
  String get remindersToastOff => ar ? 'مفيش إذن تنبيهات، افتحها من إعدادات الموبايل.' : 'No notification permission. Turn it on in the phone settings.';

  // ---- Phone side of automation ----
  String get smsLabel => ar ? 'قراءة الرسايل' : 'Message reading';
  String get smsGranted => ar ? 'الإذن متاح' : 'Permission granted';
  String get smsDenied => ar ? 'مفيش إذن لقراءة الرسايل' : 'No permission to read messages';
  String get smsDeniedBody => ar ? 'من غير الإذن مش هقدر أقرا رسايل البنك.' : 'Without it I cannot read bank messages.';
  String get smsEnable => ar ? 'اسمح' : 'Allow';
  String get smsReading => ar ? 'بيقرا...' : 'Reading...';
  String get smsNever => ar ? 'لسه مقرتش' : 'Not checked yet';
  String smsLastCheck(String when) => ar ? 'آخر قراءة $when' : 'Last check $when';
  String smsCount(int n) {
    if (ar) {
      if (n == 0) return 'مفيش رسايل جديدة';
      if (n == 1) return 'قرأت رسالة واحدة';
      if (n == 2) return 'قرأت رسالتين';
      if (n >= 3 && n <= 10) return 'قرأت $n رسايل';
      return 'قرأت $n رسالة';
    }
    return n == 1 ? 'Read 1 message' : 'Read $n messages';
  }

  // ---- Automation ----
  String get autoTitle => ar ? 'التسجيل التلقائي' : 'Automation';
  String get autoRunning => ar ? 'شغالة' : 'Running';
  String get autoPaused => ar ? 'موقوفة' : 'Paused';
  String get autoRunningSub => ar ? 'بتقرا رسايل البنك وبتسجل لوحدها' : 'Reading bank messages, writing entries';
  String get autoPausedSub => ar ? 'مش بتقرا حاجة دلوقتي' : 'Not reading anything right now';
  String get autoStop => ar ? 'وقّفها' : 'Stop';
  String get autoStart => ar ? 'شغّلها' : 'Start';
  String get autoTeach => ar ? 'علّمها' : 'Teach';
  String get autoTeachToast => ar ? 'اتعلمت واتسجلت' : 'Taught, and written';
  String get autoQueueEmpty => ar ? 'مفيش رسايل مستنية' : 'Nothing waiting';
  String get autoWroteTitle => ar ? 'كتبتها لوحدها' : 'Written automatically';
  String get autoImportTitle => ar ? 'استيراد رسايل قديمة' : 'Import old messages';
  String get autoImportSub => ar ? 'من المرسلين اللي تختارهم' : 'From the senders you pick';
  String get autoImportAction => ar ? 'استورد' : 'Import';
  String get autoImportToast => ar ? 'الاستيراد لسه مش موصول' : 'Import is not wired yet';

  String autoQueueTitle(int n) {
    if (ar) {
      if (n == 1) return 'رسالة محتاجة تتعلم';
      if (n == 2) return 'رسالتين محتاجين تتعلموا';
      if (n >= 3 && n <= 10) return '$n رسايل محتاجة تتعلم';
      return '$n رسالة محتاجة تتعلم';
    }
    return n == 1 ? '1 message to teach' : '$n messages to teach';
  }

  String autoSources(int n) {
    if (ar) {
      if (n == 1) return 'مصدر واحد';
      if (n == 2) return 'مصدرين';
      if (n >= 3 && n <= 10) return '$n مصادر';
      return '$n مصدر';
    }
    return n == 1 ? '1 source' : '$n sources';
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
  String get deletePayment => ar ? 'امسح الدفع' : 'Delete payment';
  String get paymentDeleted => ar ? 'الدفع اتمسح' : 'Payment deleted';
  String get gotIt => ar ? 'تمام' : 'Got it';
  String get orphanPayment => ar ? 'فيه دفعة الشهر ده مش مربوطة بفاتورة.' : 'A payment this month is not linked to a bill.';
  String get errDuplicateBill => ar ? 'فيه فاتورة بالاسم ده.' : 'A bill with that name already exists.';
  String deletePaymentQ(String amount, String name, String date) =>
      ar ? 'تمسح دفعة $amount لـ$name بتاريخ $date؟' : 'Delete the $amount $name payment from $date?';
  String clearedMarks(int n) => ar
      ? 'اتمسح $n تعليم مدفوع: مفيش دفعة وراهم.'
      : '$n paid ${n == 1 ? 'mark was' : 'marks were'} cleared, because no payment backed ${n == 1 ? 'it' : 'them'}.';
  String get themeLabel => ar ? 'المظهر' : 'Theme';
  String get lightLabel => ar ? 'فاتح' : 'Light';
  String get darkLabel => ar ? 'غامق' : 'Dark';
  String get languageLabel => ar ? 'اللغة' : 'Language';
  String get savedSpaceLabel => ar ? 'المساحة المحفوظة' : 'Saved space';
  String get storageNote => ar
      ? 'النسخ بياخد الـCSV على الحافظة، والتنزيل بيكتب ملف.'
      : 'Copy puts the CSV on your clipboard. Download writes a file.';
  String get closingLine => ar ? 'مفيش ربط ببنك.' : 'Nothing connects to a bank.';
  String get notSavedTitle => ar ? 'مش متحفظ على الجهاز' : 'Not saved on this device';
  String get notSavedBody => ar
      ? 'المساحة المحفوظة خلصت أو مش متاحة، فالتغيير ده على الشاشة بس.'
      : 'Storage is full or unavailable, so this change is only on screen.';
  String get closeLabel => ar ? 'اقفل' : 'Close';
  String get exportLabel => ar ? 'تصدير' : 'Export';
  String get copyCsv => ar ? 'انسخ CSV' : 'Copy CSV';
  String get downloadCsv => ar ? 'نزّل CSV' : 'Download CSV';
  String get copiedToast => ar ? 'اتنسخ' : 'Copied';
  String get copyFailed => ar ? 'مقدرتش ينسخ' : 'Could not copy';

  String get profileTitle => ar ? 'الملف' : 'Profile';
  String get newCategory => ar ? 'تصنيف جديد' : 'New category';
  String get newCategoryHint => ar ? 'اسم التصنيف' : 'Category name';
  String get pickIcon => ar ? 'اختار أيقونة' : 'Pick an icon';
  String get categoryAdded => ar ? 'التصنيف اتضاف' : 'Category added';
  String get categoryExisted => ar ? 'التصنيف ده موجود بالفعل' : 'That category already exists';
  String get suggestedLabel => ar ? 'مقترح من حركاتك' : 'Suggested from your entries';
  String get suggestedBecause => ar ? 'أكتر تصنيف استخدمته مع المحل ده' : 'the category you use most for this merchant';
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
  String get verifiedLabel => ar ? 'موثّق' : 'Verified';
  String get notVerifiedLabel => ar ? 'مش موثّق' : 'Not verified';
  String get emailLabel => ar ? 'البريد الإلكتروني' : 'Email';
  String get emailHint => 'name@example.com';
  String get sendCode => ar ? 'ابعت رمز' : 'Send code';
  String get confirmCode => ar ? 'أكد الرمز' : 'Confirm code';
  String get codeLabel => ar ? 'الرمز' : 'Code';
  String get codeSentTo => ar ? 'الرمز اتبعت لـ' : 'Code sent to';
  String get cannotReach => ar ? 'مش قادر يوصل للسيرفر لسه. مفيش حاجة اتبعتت.' : 'Cannot reach the server yet. Nothing was sent.';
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
    return rest >= 3 && rest <= 10 ? '$n أيام' : '$n يوم';
  }
  String get todayLabel => ar ? 'النهاردة' : 'today';
  String get comingNext => ar ? 'جاي بعد كده' : 'Coming next';
  String get comingBody => ar
      ? 'التصنيفات والاستيراد هيعيشوا هنا. مش هتلاقي صف قبل ما يشتغل.'
      : 'Categories and import will live here. No row appears until it works.';
  String get timeLabel => ar ? 'الوقت' : 'Time';
  String get tapAmount => ar ? 'دوس على المبلغ تفتح الآلة الحاسبة' : 'Tap the amount for the keypad';
  String get noteLabel => ar ? 'ملاحظة' : 'Note';
  String get notePlaceholder => ar ? 'اختياري' : 'Optional';
  String get incomeType => ar ? 'دخل' : 'Income';
  String get transferType => ar ? 'تحويل' : 'Transfer';
  String get errDate => ar ? 'اختار التاريخ.' : 'Pick a date.';
  String get errAccount => ar ? 'اختار حساب الأول.' : 'Pick an account first.';
  String get errSameAccount => ar ? 'اختار حسابين مختلفين.' : 'Pick two different accounts.';

  String get totalAcross => ar ? 'إجمالي كل الحسابات' : 'Total across accounts';
  String get accountsHint => ar ? 'الرصيد الافتتاحي زائد كل اللي بتسجله بيدي الرصيد الحالي.' : 'Opening balance plus everything you log gives the current balance.';
  String get openingBalance => ar ? 'الرصيد الافتتاحي' : 'Opening balance';
  String get addAccount => ar ? 'أضف حساب' : 'Add account';
  String get editAccount => ar ? 'عدّل الحساب' : 'Edit account';
  String get accountName => ar ? 'الاسم' : 'Name';
  String get accountKind => ar ? 'النوع' : 'Type';
  String get accountNamePlaceholder => ar ? 'كاش، CIB، فودافون كاش' : 'Cash, CIB, Vodafone Cash';
  String get noAccounts => ar ? 'لسه مفيش حسابات.' : 'No accounts yet.';
  String get errAccountName => ar ? 'اكتب اسم للحساب.' : 'Give the account a name.';
  String get kindCash => ar ? 'كاش' : 'Cash';
  // The user asked for حساب بنكي here rather than the bundle's حساب بنك.
  String get kindBank => ar ? 'حساب بنكي' : 'Bank account';
  String get kindWallet => ar ? 'محفظة إلكترونية' : 'Mobile wallet';
  String get kindCard => ar ? 'بطاقة ائتمان' : 'Credit card';

  String get noResults => ar ? 'مفيش حاجة مطابقة للفلتر ده.' : 'Nothing matches this filter.';
  String get noEntries => ar ? 'مفيش حركات في الشهر ده.' : 'No entries in this month.';
  String get noEntriesHint => ar ? 'دوس ضيف عشان تسجل أول حركة.' : 'Tap Add to log your first one.';

  /// Arabic counts the noun by the number: 3 to 10 take the plural, 11 to 99
  /// and 100+ take the singular, and 1 and 2 have their own words.
  String entriesCount(int n) {
    if (ar) {
      if (n == 0) return 'لا حركات';
      if (n == 1) return 'حركة واحدة';
      if (n == 2) return 'حركتان';
      final int rest = n % 100;
      return rest >= 3 && rest <= 10 ? '$n حركات' : '$n حركة';
    }
    return n == 1 ? '1 entry' : '$n entries';
  }

  // Developer notes, ours rather than the app's: no equivalent in the bundle.
  String get nextBatch => ar ? 'الشاشة دي في الدفعة الجاية' : 'This screen comes in the next batch';
  String get demoNote => ar ? 'بيانات تجريبية لحد ما نربط الـ API' : 'Demo data until the API is wired';
}
