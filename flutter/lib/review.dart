/// Review-only switches, set from the URL when a screen is captured for
/// review. All of them are inert in normal use: an empty sheet name, no seeded
/// bill, and budgets closed.
///
/// The point of the seeded bill is to drive the same store call the sheet's
/// Save button drives, so a capture can show where a bill he adds lands in the
/// day order and how the hero total picks it up.
String reviewSheet = '';

/// Day of the month for a bill seeded through the store at startup, or 0 for
/// no seeded bill.
int reviewAddBillDay = 0;

/// Opens the budget rows in edit mode.
bool reviewBudgetEdit = false;

/// Opens the add-account sheet on the Accounts screen.
bool reviewAccountSheet = false;

/// Seeds this many held guest entries and puts the app in account mode, so
/// the banner's two actions can be captured doing what they do.
int reviewPending = 0;

/// Sets the month start day before the first frame, so the header can be
/// captured showing a period rather than a calendar month.
int reviewMonthStart = 0;

/// Makes a bill called Rent with no category of its own, then pays it through
/// the same store call the Pay button makes. A capture of the Rent row in
/// Activity then proves which category a bill payment carries.
bool reviewPayRent = false;

/// Which category control the entry page draws: 0 is the current chip wrap,
/// 1 a tile grid, 2 a scrolling pill row, 3 a single field with a picker.
int reviewCats = 0;

/// Opens the sign-in screen at startup, for capturing its states.
bool reviewSignIn = false;

/// Pushes the Settings page at startup, so a capture can show it without a tap.
bool reviewSettings = false;

/// Review only: a name to draw on the account card, and whether the badge is
/// on, so a capture can show the card as he sees it rather than empty.
String reviewProfileName = '';
bool reviewVerified = false;

/// Review only: open the name and phone editor on launch.
bool reviewIdentity = false;

/// Draws the app in this accent for a capture, instead of the saved one.
String reviewAccent = '';

/// Pushes the Automation page at startup, for capturing its states.
bool reviewAutomation = false;

/// Review hook: `?balances=1` draws the accounts block on Home. It is held out
/// of a release build until he has approved the way it looks, so the flag is
/// the only thing that turns it on.
bool reviewBalances = false;

/// Review hook: `?pieanim=1` replays the accounts pie's draw-in every couple of
/// seconds, so the animation can be recorded. Review only; never on a phone.
bool reviewPieAnim = false;

/// Fills the Automation page's unread queue, so both of its states can be
/// captured. The queue itself is the device side's to supply.
bool reviewQueue = false;

/// Opens the import sheet on the Automation page at this step: '' for none,
/// 'period' or 'senders'.
String reviewImport = '';

/// Review hook: which FROM WHEN range the import sheet opens on, as the index
/// the chips use (0 all, 1 week, 2 month, 3 quarter, 4 year). It lets the same
/// screen be captured at two ranges, which is how the counts are checked.
int reviewImportRange = -1;
bool reviewLinkHeld = false;

/// Review hook: `?ignoreheld=1` drops the first waiting message's sender, the
/// same call the Ignore button makes, so the held list can be looked at without
/// a tap landing on it.
bool reviewIgnoreHeld = false;

/// Review hook: show the first-launch notification ask without a first launch.
bool reviewRemindAsk = false;

/// Pushes the sign-up verification step, so a capture can look at it.
bool reviewVerifyOpen = false;

/// Opens the sign-up verification step in its code state, drawn from a
/// stand-in answer so a capture can look at it without sending mail.
bool reviewVerifyCode = false;

/// Runs a set of stand-in messages through the real automation pipeline at
/// startup, so its page can be captured on a browser that has no SMS access.
/// Nothing about it is a special path: it calls the same store call the phone
/// does.
bool reviewSmsSim = false;

/// Opens the entry sheet with this type ('out', 'in', 'xfer'), or '' for none.
String reviewEntrySheet = '';

/// Seeds one entry through the store at startup, of this type ('out', 'in',
/// 'xfer'), or '' for none, so a capture can show where a saved entry lands.
String reviewAddEntry = '';

/// Opens the goal sheet on the Accounts screen, for captures.
String reviewGoalSheet = '';

/// Seeds one goal through the store at startup, the same call the goal
/// sheet's Save makes.
bool reviewAddGoal = false;

/// Fires one of Home's quick tiles through the tile's own callback, of
/// 'out', 'in', 'xfer' or 'budget', so a capture can show where it leads.
String reviewQuick = '';

/// Review hook: `?notour=1` skips the first-run tour, so a capture of a sheet
/// is not hidden behind it on a fresh profile.
bool reviewNoTour = false;

/// Review hook: `?onboard=1` shows the first-run tour even on an install that
/// has already seen it, so both locales can be captured.
bool reviewOnboard = false;

/// Review hook: `?acct=1` opens the first account's detail page after the seed,
/// so a screen reachable only by a tap can still be looked at.
bool reviewAccountDetail = false;

/// Review hook: `?manycur=1` seeds eight accounts in eight currencies, so the
/// currency breakdown can be looked at with more slices than a person is
/// likely to have rather than with the two the sample data carries.
bool reviewManyCurrencies = false;

/// Review hook: `?ladder=1` draws the small-type ladder: three strings that
/// have been misread at small sizes, set at nine sizes in the app's own
/// face and weights, so the Arabic floor can be measured rather than guessed.
bool reviewLadder = false;

/// Review hook: `?signedout=1` keeps the session out even when the seed is
/// loaded, so the gate, the lock and sign-in can be captured with a ledger
/// behind them instead of an empty first-run install.
bool reviewSignedOut = false;

/// Review hook: `?multicur=1` adds one account held in dollars, so the
/// per-currency split can be looked at without inventing data by hand.
bool reviewMultiCurrency = false;

/// Review only: opens the category manage sheet for this category id, so the
/// rename / move / delete commands can be captured without tapping through the
/// entry form first.
String reviewCatManage = '';

/// Review only: ticks the first row on Activity, so the selection bar and what
/// sits at the bottom with it can be captured.
bool reviewSelectFirst = false;

/// Review only: opens the custom bank sheet (name he types, logo he picks) on
/// the Accounts screen, so it can be captured without tapping the picker first.
bool reviewCustomBank = false;

/// Review only: opens the category edit sheet (name, emoji, picture) for this
/// category id.
String reviewCatEdit = '';

/// Review only: opens the delete walk for this category id, straight to the
/// first entry, so a capture can show a row mid-walk.
String reviewCatWalk = '';

/// Review only: opens the edit sheet for the account with this id, so the
/// delete action can be looked at without tapping through the list.
String reviewEditAccount = '';

/// Review only: builds the Home hero for a design check. 'over' is his own
/// numbers - a period over its income, on a 30 day cycle, day
/// 23 of 30 - and 'left' is the same accounts in a period that has money left.
String reviewHero = '';
