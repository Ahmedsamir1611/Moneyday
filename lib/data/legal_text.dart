/// The words on the two legal pages.
///
/// Both documents are bundled with the app rather than fetched, so they open
/// with no connection. The text is the drafted terms and privacy documents as
/// they were handed over, with one substitution: the contact placeholder became
/// the developer's address. Nothing else was reworded.
///
/// Each document is a list of blocks - a section heading, a paragraph, or a
/// bullet - so the page can set them apart without the text carrying markdown
/// markers on screen.
library;

/// One block of a legal document.
class LegalBlock {
  const LegalBlock(this.kind, this.text, {this.lead = ''});

  /// 0 paragraph, 1 section heading, 2 bullet, 3 a paragraph that opens with a
  /// lead-in, 4 a bullet that does.
  final int kind;

  /// The sentence, without its lead-in.
  final String text;

  /// The lead-in that names the thing this block is about, set in bold. Empty
  /// on every other kind. The documents use it to name a field or a service and
  /// then explain it, and the weight is the hierarchy: the sentence without it
  /// reads as one long list.
  final String lead;
}

const List<LegalBlock> kTermsEn = <LegalBlock>[
  LegalBlock(0, r'''Last updated: 23 December 2026'''),
  LegalBlock(1, r'''1. What you are agreeing to'''),
  LegalBlock(0, r'''Moneyday is an Android app that keeps a record of your money. It is made by Ahmed Samir, an individual developer. By installing it and using it, you agree to these terms. If you do not agree with them, do not use the app.'''),
  LegalBlock(1, r'''2. What Moneyday is not'''),
  LegalBlock(0, r'''Moneyday is not a bank, not a payment service and not a financial adviser. It does not move money, it is not connected to your bank, and it cannot see your real balance. Every figure in the app is a record that you made or that the app made for you from a message you allowed it to read. Decisions about your money are yours.'''),
  LegalBlock(1, r'''3. Your account'''),
  LegalBlock(2, r'''Give an email address you can receive mail at, because that is where the confirmation and password-reset mail goes.'''),
  LegalBlock(2, r'''Keep your password to yourself. What happens under your account is your responsibility.'''),
  LegalBlock(2, r'''One account per person. Do not share an account.'''),
  LegalBlock(2, r'''Tell the developer at once if you think someone else has your account.'''),
  LegalBlock(1, r'''4. Your data stays yours'''),
  LegalBlock(0, r'''What you put into Moneyday belongs to you. You give permission to store it and process it so the app can work, on the services named in the privacy policy: Supabase for the database and pictures, Cloudflare for the download page and the receipt reader, Brevo for email, and Google if you sign in with Google. That permission covers running the app and nothing else.'''),
  LegalBlock(1, r'''5. Bank messages'''),
  LegalBlock(0, r'''Turning on message reading asks for permission to read your SMS, and the app only reads it after you say yes. The app can misread a message: a wrong amount, a wrong merchant, the wrong direction, or a message it does not recognise at all. What it creates is a starting point, not a statement of what your bank did. Check the entries against your bank, and correct anything that is wrong. The record you keep is your responsibility.'''),
  LegalBlock(1, r'''6. Receipt reading'''),
  LegalBlock(0, r'''Reading a receipt photo is a guess made by an AI model. It can be wrong, and the app is built to say so rather than invent a total it could not read. The limit is 40 reads a day per account. Do not rely on a receipt read for anything that matters.'''),
  LegalBlock(1, r'''7. Guest mode'''),
  LegalBlock(0, r'''If you choose to continue without an account, everything stays on this phone and nowhere else. Uninstalling the app, clearing its data, or losing the phone loses it. There is no other copy.'''),
  LegalBlock(1, r'''8. The service'''),
  LegalBlock(0, r'''There is nothing to pay to use Moneyday today, and nothing to buy inside it. The app is provided as it is. It can change, it can be unavailable for a while, and it can be stopped. Keep your own copy of anything you cannot afford to lose: the app can write a backup file and reports, and you should keep one somewhere safe.'''),
  LegalBlock(1, r'''9. No warranty, and the limit of liability'''),
  LegalBlock(0, r'''To the extent the law allows, the app comes with no warranty of any kind, and the developer is not liable for lost data, lost money, or decisions you take from what the app shows. Nothing in these terms limits any right you have under the law that cannot be limited.'''),
  LegalBlock(1, r'''10. Fair use'''),
  LegalBlock(0, r'''Do not use Moneyday to break the law. Do not try to break into the service or into another person's account. Do not copy the app and sell it.'''),
  LegalBlock(1, r'''11. Ending it'''),
  LegalBlock(0, r'''You can stop using Moneyday whenever you like: sign out, or ask for your account to be deleted as the privacy policy describes. The developer can close an account that breaks these terms, and will say why by email where that is possible.'''),
  LegalBlock(1, r'''12. Changes to these terms'''),
  LegalBlock(0, r'''A new version is dated and shown in the app before it takes effect. Using the app after that date means you accept the new version.'''),
  LegalBlock(1, r'''13. Contact'''),
  LegalBlock(0, r'''ahmedmsamir8@gmail.com'''),
];

const List<LegalBlock> kTermsAr = <LegalBlock>[
  LegalBlock(0, r'''آخر تحديث: ٢٣ ديسمبر ٢٠٢٦'''),
  LegalBlock(1, r'''١. إنت موافق على إيه'''),
  LegalBlock(0, r'''Moneyday تطبيق أندرويد بيسجّل فلوسك. من صنع أحمد سمير، مطوّر فرد. بتحميله واستخدامه، إنت موافق على الشروط دي. ولو مش موافق عليها، متستخدمش التطبيق.'''),
  LegalBlock(1, r'''٢. Moneyday مش إيه'''),
  LegalBlock(0, r'''Moneyday مش بنك، ولا خدمة دفع، ولا مستشار مالي. مش بينقل فلوس، ومش متوصل ببنكك، ومش شايف رصيدك الحقيقي. كل رقم في التطبيق هو سجل إنت عملته أو التطبيق عمله لك من رسالة إنت سمحت له يقراها. القرارات اللي بتخص فلوسك بتاعتك إنت.'''),
  LegalBlock(1, r'''٣. حسابك'''),
  LegalBlock(2, r'''ادّي بريد إلكتروني تقدر تستقبل عليه، لأن رسائل التأكيد واستعادة كلمة السر بتروح عليه.'''),
  LegalBlock(2, r'''خلي كلمة سرك لنفسك. اللي بيحصل تحت حسابك مسؤوليتك.'''),
  LegalBlock(2, r'''حساب واحد لكل شخص. متشاركش حسابك مع حد.'''),
  LegalBlock(2, r'''قول للمطوّر على طول لو حسّيت إن حد تاني معاه حسابك.'''),
  LegalBlock(1, r'''٤. بياناتك بتفضل بتاعتك'''),
  LegalBlock(0, r'''اللي بتحطه في Moneyday بتاعك إنت. إنت بتسمح بتخزينه ومعالجته عشان التطبيق يشتغل، على الخدمات المذكورة في سياسة الخصوصية: Supabase لقاعدة البيانات والصور، و Cloudflare لصفحة التحميل وقارئ الإيصالات، و Brevo للإيميل، وجوجل لو دخلت بحساب جوجل. الإذن ده بيغطي تشغيل التطبيق ومش أكتر.'''),
  LegalBlock(1, r'''٥. رسائل البنك'''),
  LegalBlock(0, r'''تشغيل قراءة الرسائل بيطلب إذن قراءة الـ SMS، والتطبيق مش بيقراها غير لما إنت توافق. التطبيق ممكن يقرا الرسالة غلط: مبلغ غلط، أو تاجر غلط، أو اتجاه غلط، أو رسالة مش فاهمها أصلاً. اللي بيعمله نقطة بداية، مش كشف من البنك. راجع الحركات على بنكك وصلّح اللي غلط. السجل اللي إنت بتحتفظ بيه مسؤوليتك.'''),
  LegalBlock(1, r'''٦. قراءة الإيصالات'''),
  LegalBlock(0, r'''قراءة صورة إيصال تخمين بيعمله موديل ذكاء اصطناعي. ممكن يغلط، والتطبيق معمول عشان يقول كده بدل ما يخترع إجمالي مش قادر يقراه. الحد ٤٠ قراية في اليوم لكل حساب. متعتمدش على قراية إيصال في أي حاجة مهمة.'''),
  LegalBlock(1, r'''٧. وضع الضيف'''),
  LegalBlock(0, r'''لو اخترت تكمّل من غير حساب، كل حاجة بتفضل على الموبايل ده وبس. شيل التطبيق أو امسح بياناته أو ضيّع الموبايل، تروح. مفيش نسخة تانية.'''),
  LegalBlock(1, r'''٨. الخدمة'''),
  LegalBlock(0, r'''مفيش حاجة تدفعها عشان تستخدم Moneyday النهارده، ومفيش حاجة تشتريها جواه. التطبيق بيقدّم زي ما هو. ممكن يتغيّر، وممكن يوقف فترة، وممكن يتوقف خالص. احتفظ بنسختك إنت من أي حاجة مش قادر تخسرها: التطبيق بيعمل ملف باك أب وتقارير، وخلي واحدة منهم في مكان أمين.'''),
  LegalBlock(1, r'''٩. مفيش ضمان، وحدود المسؤولية'''),
  LegalBlock(0, r'''بالقدر اللي القانون بيسمح بيه، التطبيق بيجي من غير أي ضمان، والمطوّر مش مسؤول عن بيانات ضاعت ولا فلوس ضاعت ولا قرارات خدتها بناءً على اللي التطبيق بيوريه. ومفيش حاجة في الشروط دي بتقلّل من أي حق ليك القانون بيديهولك ومش ممكن التنازل عنه.'''),
  LegalBlock(1, r'''١٠. الاستخدام العادل'''),
  LegalBlock(0, r'''متستخدمش Moneyday في حاجة تخالف القانون. متحاولش تخترق الخدمة أو حساب حد تاني. متنسخش التطبيق وتبيعه.'''),
  LegalBlock(1, r'''١١. الإنهاء'''),
  LegalBlock(0, r'''تقدر تبطّل تستخدم Moneyday وقت ما تحب: اخرج من الحساب، أو اطلب مسح حسابك بالطريقة اللي في سياسة الخصوصية. والمطوّر يقدر يقفل حساب بيخالف الشروط دي، وهيقول السبب بالإيميل لو ده ممكن.'''),
  LegalBlock(1, r'''١٢. تغييرات في الشروط'''),
  LegalBlock(0, r'''النسخة الجديدة بتتأرّخ وبتتعرض في التطبيق قبل ما تتنفّذ. واستخدامك للتطبيق بعد التاريخ ده معناه إنك موافق على النسخة الجديدة.'''),
  LegalBlock(1, r'''١٣. التواصل'''),
  LegalBlock(0, r'''ahmedmsamir8@gmail.com'''),
];

const List<LegalBlock> kPrivacyEn = <LegalBlock>[
  LegalBlock(0, r'''Last updated: 23 December 2026'''),
  LegalBlock(0, r'''Moneyday is a personal money-tracking app for Android. This page says what the app does with your information. It describes what this app actually does today, not what apps like it usually do.'''),
  LegalBlock(1, r'''Who runs it'''),
  LegalBlock(0, r'''Moneyday is made by Ahmed Samir, an individual developer. There is no company behind it. You can write to him at ahmedmsamir8@gmail.com.'''),
  LegalBlock(1, r'''What the app collects'''),
  LegalBlock(3, r'''When you create an account you give an email address and a password, and a name if you want one. If you sign in with Google, Google confirms who you are and the app receives your email address and your Google account ID. The app never sees your Google password. Your own password is kept hashed by the sign-in service; nobody, the developer included, can read it.''', lead: r'''Your account.'''),
  LegalBlock(3, r'''The accounts, entries, categories, budgets, goals and bills you create: amounts, dates, the merchant or description text you type, tags, and which account and category each one belongs to.''', lead: r'''Your money records.'''),
  LegalBlock(3, r'''Your name or names, profile picture, language, country, currency, theme, accent colour, the day your month starts, and your automation rules.''', lead: r'''Your settings.'''),
  LegalBlock(3, r'''A profile picture, and any receipt photo you attach to an entry. Pictures are shrunk before they are stored, to 1400 pixels on the long side.''', lead: r'''Pictures.'''),
  LegalBlock(3, r'''With your permission the app reads your bank SMS on the phone and uses the sender, the amount, the date and the merchant name to create entries. Two things you should know:''', lead: r'''Bank messages, only if you turn this on.'''),
  LegalBlock(2, r'''A message that only carries a one-time code is dropped on the phone before anything can be stored or shown.'''),
  LegalBlock(2, r'''A message the app cannot read is kept so you can teach it what the message means. That message's text, its sender and its time are saved with your automation settings, and your automation settings are stored on your account.'''),
  LegalBlock(3, r'''When you ask the app to read a receipt photo, the photo goes to Cloudflare Workers AI, which reads the total and the merchant and sends them back. The app's own server does not keep the photo. There is a limit of 40 reads a day per account.''', lead: r'''Receipt reading, only if you use it.'''),
  LegalBlock(3, r'''No location, no contacts, no calendar, no advertising identifier, and no analytics or crash-reporting software. It never opens your camera, and it reads no file on your phone except the picture or the backup file you pick yourself.''', lead: r'''What the app does not collect.'''),
  LegalBlock(1, r'''Where it is stored'''),
  LegalBlock(4, r'''Supabase, a hosted database and file store, in Frankfurt, Germany, inside the European Union. Your rows, your pictures and your automation settings live there.''', lead: r'''On your account:'''),
  LegalBlock(4, r'''a copy of your records in the app's private storage, so the app opens fast and works when the connection drops. Your session token, your app-lock passcode (as a salted hash) and your display preferences exist only on the phone.''', lead: r'''On your phone:'''),
  LegalBlock(4, r'''sign-up, confirmation and password-reset mail is sent through Brevo, using the developer's Brevo account. Your email address is passed to Brevo for that purpose only.''', lead: r'''Email:'''),
  LegalBlock(4, r'''both run on Cloudflare, which keeps standard server logs: the address a request came from, the time, and the file or route requested.''', lead: r'''The download page and the receipt reader'''),
  LegalBlock(1, r'''Who can see your data'''),
  LegalBlock(0, r'''Each row and each picture belongs to the account that wrote it, and the database returns only your own rows to your own signed-in session. Access without signing in is refused, so nobody can read the data by calling the database directly.'''),
  LegalBlock(0, r'''The developer runs the project and holds its administrative credentials. That means he can technically reach the database, for example to fix a problem or restore something you lost. He will not read your entries except when you ask him to look at something, or when the law requires it.'''),
  LegalBlock(0, r'''Your data is never sold, never used for advertising, and never handed to anyone else for their own purposes.'''),
  LegalBlock(1, r'''How long it is kept, and how to delete it'''),
  LegalBlock(0, r'''Your data stays while your account exists.'''),
  LegalBlock(0, r'''Inside the app, deleting an entry or an account marks it as deleted and hides it. The row itself stays in the database with the time it was deleted, so your other devices learn what happened. Deleting something in the app does not erase it.'''),
  LegalBlock(0, r'''There is no way to erase an account from inside the app. If you want your account and everything in it gone, write to ahmedmsamir8@gmail.com from the address you signed up with and ask for the account to be erased. Today that is a manual step, done by the developer, and it cannot be undone: your rows, your pictures and your sign-in record all go.'''),
  LegalBlock(0, r'''On the phone, signing out ends the session and removes the token, but the copy of your records stays in the app's storage, set aside, until you sign in with another account or uninstall the app. Uninstalling removes everything the app kept on that phone.'''),
  LegalBlock(1, r'''Your rights'''),
  LegalBlock(0, r'''You can see and correct everything the app holds, because it is all on your screens. You can take a copy of your records out of the app: Excel and PDF reports, and a backup file. You can ask for a copy or for deletion by writing to the address above. If you are in the European Union, this is how you use your rights under the GDPR.'''),
  LegalBlock(1, r'''Security'''),
  LegalBlock(0, r'''Everything travels over an encrypted connection (HTTPS). Your phone encrypts its own storage, the app's files sit in the app's private area where other apps cannot read them, and the app is excluded from Android's cloud backup and device transfer, so your session token is not copied off the phone. You can set a passcode and open the app with your fingerprint or face.'''),
  LegalBlock(0, r'''On top of that, every copy of your records on the phone is sealed before it is written: the cached tables, the changes waiting to be sent, and the copy the app paints from when it opens. The seal is AES-256-GCM. The key is a 256-bit key made inside the phone's Android Keystore, one per account. It never leaves the Keystore, the app cannot read its own key, and the key is not derived from your passcode and is not tied to your screen lock, so changing the lock on your phone does not make your records unreadable.'''),
  LegalBlock(0, r'''If the phone cannot use its key at the moment a value is written, the app keeps that value unsealed rather than lose it, and seals it the next time it saves.'''),
  LegalBlock(0, r'''If a sealed copy cannot be opened, because the key is gone or the file is damaged, the app does not show you an empty account as if that were the truth. It says the copy on the phone is locked and pulls your records from your account again.'''),
  LegalBlock(0, r'''Two things are not sealed, and you should know both. Entries you add without signing in are kept on the phone in the clear, because there is no account key to seal them with. Pictures are saved as ordinary image files in the app's private storage, both the receipt photos you attach and your profile picture. The lock covers your records, not the pictures.'''),
  LegalBlock(1, r'''Children'''),
  LegalBlock(0, r'''Moneyday is for adults. You must be 18 or older to use it.'''),
  LegalBlock(1, r'''Changes'''),
  LegalBlock(0, r'''If this policy changes, the new version is dated and shown in the app before it takes effect. Using the app after that date means you accept it.'''),
  LegalBlock(1, r'''Contact'''),
  LegalBlock(0, r'''ahmedmsamir8@gmail.com'''),
];

const List<LegalBlock> kPrivacyAr = <LegalBlock>[
  LegalBlock(0, r'''آخر تحديث: ٢٣ ديسمبر ٢٠٢٦'''),
  LegalBlock(0, r'''Moneyday تطبيق أندرويد شخصي لمتابعة الفلوس. الصفحة دي بتقول التطبيق بيعمل إيه في معلوماتك. بتوصف اللي التطبيق بيعمله فعلاً دلوقتي، مش اللي التطبيقات الشبيهة بتعمله عادةً.'''),
  LegalBlock(1, r'''مين اللي بيشغّل التطبيق'''),
  LegalBlock(0, r'''Moneyday من صنع أحمد سمير، مطوّر فرد. مفيش شركة وراه. تقدر تكتب له على ahmedmsamir8@gmail.com.'''),
  LegalBlock(1, r'''التطبيق بيجمع إيه'''),
  LegalBlock(3, r'''لما تعمل حساب، بتدّي بريد إلكتروني وكلمة سر، واسم لو حبيت. ولو دخلت بحساب جوجل، جوجل بتأكّد مين إنت والتطبيق بياخد بريدك ومعرّف حساب جوجل بتاعك. التطبيق عمره ما بيشوف كلمة سر جوجل. كلمة سرك إنت بتتخزن كـ hash عند خدمة تسجيل الدخول؛ محدش يقدر يقراها، ولا المطوّر.''', lead: r'''حسابك.'''),
  LegalBlock(3, r'''الحسابات والحركات والتصنيفات والميزانيات والأهداف والفواتير اللي بتعملها: المبالغ والتواريخ واسم التاجر أو الوصف اللي بتكتبه والوسوم، وكل حركة تابعة لأنهي حساب وأنهي تصنيف.''', lead: r'''سجلات فلوسك.'''),
  LegalBlock(3, r'''اسمك أو أسماءك، وصورة البروفايل، واللغة والبلد والعملة والثيم ولون الـ accent، واليوم اللي بيبدأ بيه شهرك، وقواعد الأتمتة بتاعتك.''', lead: r'''إعداداتك.'''),
  LegalBlock(3, r'''صورة البروفايل، وأي صورة إيصال بتربطها بحركة. الصور بتتصغّر قبل ما تتخزن، لحوالي ١٤٠٠ بكسل في أطول ضلع.''', lead: r'''الصور.'''),
  LegalBlock(3, r'''بإذنك، التطبيق بيقرا رسائل البنك (SMS) على الموبايل، وبيستخدم المرسل والمبلغ والتاريخ واسم التاجر عشان يعمل حركات. حاجتين لازم تعرفهم:''', lead: r'''رسائل البنك، بس لو إنت فعّلتها.'''),
  LegalBlock(2, r'''أي رسالة فيها كود تحقّق بس بتترمي على الموبايل قبل ما يتخزن أو يظهر أي حاجة منها.'''),
  LegalBlock(2, r'''أي رسالة التطبيق مش عارف يقراها بتتحفظ عشان إنت تعلّمه معناها. نص الرسالة دي والمرسل ووقتها بيتحفظوا مع إعدادات الأتمتة بتاعتك، وإعدادات الأتمتة بتتخزن على حسابك.'''),
  LegalBlock(3, r'''لما تطلب من التطبيق يقرا صورة إيصال، الصورة بتروح لـ Cloudflare Workers AI، اللي بيقرا الإجمالي واسم التاجر ويرجّعهم. سيرفر التطبيق نفسه مش بيحتفظ بالصورة. الحد ٤٠ قراية في اليوم لكل حساب.''', lead: r'''قراءة الإيصالات، بس لو إنت استخدمتها.'''),
  LegalBlock(3, r'''مفيش موقع، ولا جهات اتصال، ولا تقويم، ولا معرّف إعلانات، ولا أي برنامج تحليلات أو تتبّع أعطال. ومفيش وصول للكاميرا خالص، ومش بيقرا أي ملف على موبايلك غير الصورة أو ملف الباك أب اللي إنت بتختاره بنفسك.''', lead: r'''اللي التطبيق مش بيجمعه.'''),
  LegalBlock(1, r'''بيتخزن فين'''),
  LegalBlock(4, r'''Supabase، قاعدة بيانات ومخزن ملفات مستضاف، في فرانكفورت بألمانيا، جوه الاتحاد الأوروبي. سجلاتك وصورك وإعدادات الأتمتة بتاعتك موجودة هناك.''', lead: r'''على حسابك:'''),
  LegalBlock(4, r'''نسخة من سجلاتك في مساحة التطبيق الخاصة، عشان التطبيق يفتح بسرعة ويشتغل لما النت يقطع. توكن الجلسة، وكود قفل التطبيق (كـ hash مملّح)، وإعدادات العرض بتاعتك موجودين على الموبايل بس.''', lead: r'''على موبايلك:'''),
  LegalBlock(4, r'''رسائل التسجيل والتأكيد واستعادة كلمة السر بتتبعت عن طريق Brevo، بحساب المطوّر على Brevo. بريدك بيتبعت لـ Brevo للغرض ده بس.''', lead: r'''الإيميل:'''),
  LegalBlock(4, r'''الاتنين شغالين على Cloudflare، واللي بيحتفظ بسجلات السيرفر العادية: العنوان اللي جاي منه الطلب، والوقت، والملف أو المسار المطلوب.''', lead: r'''صفحة التحميل وقارئ الإيصالات'''),
  LegalBlock(1, r'''مين يقدر يشوف بياناتك'''),
  LegalBlock(0, r'''كل سطر وكل صورة تابعين للحساب اللي كتبهم، وقاعدة البيانات بترجّع سطورك إنت بس للجلسة بتاعتك إنت. الوصول من غير تسجيل دخول مرفوض، يعني محدش يقدر يقرا البيانات بالاتصال بقاعدة البيانات على طول.'''),
  LegalBlock(0, r'''المطوّر هو اللي بيشغّل المشروع ومعاه صلاحيات الإدارة. يعني من الناحية التقنية يقدر يوصل لقاعدة البيانات، مثلاً عشان يصلّح مشكلة أو يرجّع حاجة ضاعت منك. مش هيقرا حركاتك غير لما تطلب منه يبص على حاجة، أو لما القانون يلزمه.'''),
  LegalBlock(0, r'''بياناتك عمرها ما بتتباع، ولا بتتستخدم في إعلانات، ولا بتتسلّم لحد تاني لأغراضه.'''),
  LegalBlock(1, r'''بتتحفظ قد إيه، وبتتمسح إزاي'''),
  LegalBlock(0, r'''بياناتك بتفضل موجودة طول ما حسابك موجود.'''),
  LegalBlock(0, r'''جوه التطبيق، لما تمسح حركة أو حساب، بيتعلّم عليه إنه متمسوح وبيتخفي. السطر نفسه بيفضل في قاعدة البيانات ومعاه وقت المسح، عشان أجهزتك التانية تعرف إيه اللي حصل. يعني المسح جوه التطبيق مش بيمسح حاجة فعلاً.'''),
  LegalBlock(0, r'''ومفيش طريقة تمسح الحساب من جوه التطبيق. لو عايز حسابك وكل اللي فيه يتمسحوا، اكتب على ahmedmsamir8@gmail.com من نفس البريد اللي سجّلت بيه واطلب مسح الحساب. دلوقتي دي خطوة يدوية بيعملها المطوّر، ومش ممكن ترجّعها: سطورك وصورك وسجل تسجيل الدخول بتاعك كلهم بيروحوا.'''),
  LegalBlock(0, r'''على الموبايل: الخروج من الحساب بينهي الجلسة وبيمسح التوكن، بس نسخة سجلاتك بتفضل في مساحة التطبيق، متحطّة على جنب، لحد ما تدخل بحساب تاني أو تشيل التطبيق. شيل التطبيق بيمسح كل حاجة التطبيق حفظها على الموبايل ده.'''),
  LegalBlock(1, r'''حقوقك'''),
  LegalBlock(0, r'''تقدر تشوف وتصلّح كل حاجة التطبيق شايلها، لأنها كلها على شاشاتك. وتقدر تطلع نسخة من سجلاتك بره التطبيق: تقارير Excel و PDF، وملف باك أب. وتقدر تطلب نسخة أو تطلب المسح بالكتابة على العنوان اللي فوق. ولو إنت في الاتحاد الأوروبي، دي طريقة استخدام حقوقك تحت GDPR.'''),
  LegalBlock(1, r'''الأمان'''),
  LegalBlock(0, r'''كل حاجة بتمشي على اتصال مشفّر (HTTPS). وموبايلك بيشفّر مساحته بنفسه، وملفات التطبيق في مساحته الخاصة اللي التطبيقات التانية مش بتقدر تقراها، والتطبيق مستثنى من الباك أب السحابي ومن النقل بين الأجهزة في أندرويد، فتوكن الجلسة بتاعتك مش بيتنقل من الموبايل. وتقدر تحط كود قفل وتفتح التطبيق ببصمة الإصبع أو الوش.'''),
  LegalBlock(0, r'''وفوق ده، كل نسخة من سجلاتك على الموبايل بتتشفر قبل ما تتكتب: الجداول المخزّنة، والتغييرات المستنية تتبعت، والنسخة اللي التطبيق بيرسم منها لما بيفتح. التشفير AES-256-GCM، والمفتاح مفتاح ٢٥٦ بت بيتولّد جوه Android Keystore بتاع الموبايل، مفتاح لكل حساب. المفتاح عمره ما بيخرج من الـ Keystore، والتطبيق نفسه مش قادر يقرا المفتاح بتاعه، والمفتاح مش متولّد من كود القفل بتاعك ولا مربوط بقفل الشاشة، فتغيير قفل موبايلك مش بيخلّي سجلاتك مش مقروءة.'''),
  LegalBlock(0, r'''ولو الموبايل مش قادر يستخدم مفتاحه في لحظة كتابة قيمة، التطبيق بيسيب القيمة دي من غير تشفير بدل ما يضيّعها، وبيشفّرها أول مرة يحفظ بعدها.'''),
  LegalBlock(0, r'''ولو نسخة مشفّرة مش عرفت تتفتح، لأن المفتاح راح أو الملف اتلف، التطبيق مش بيوريك حساب فاضي كأنه الحقيقة. بيقولك إن النسخة اللي على الموبايل مقفولة، وبيرجع يجيب سجلاتك من حسابك تاني.'''),
  LegalBlock(0, r'''وحاجتين مش مشفّرين، ولازم تعرفهم الاتنين. الحركات اللي بتضيفها من غير ما تسجّل دخول بتفضل على الموبايل مكشوفة، لأن مفيش مفتاح حساب تتشفر بيه. والصور بتتحفظ كملفات صور عادية في مساحة التطبيق الخاصة، سواء صور الإيصالات اللي بتربطها أو صورة البروفايل. القفل بيغطي سجلاتك، مش الصور.'''),
  LegalBlock(1, r'''الأطفال'''),
  LegalBlock(0, r'''Moneyday للكبار. لازم يكون عندك ١٨ سنة أو أكتر عشان تستخدمه.'''),
  LegalBlock(1, r'''التغييرات'''),
  LegalBlock(0, r'''لو السياسة دي اتغيّرت، النسخة الجديدة بتتأرّخ وبتتعرض في التطبيق قبل ما تتنفّذ. واستخدامك للتطبيق بعد التاريخ ده معناه إنك موافق عليها.'''),
  LegalBlock(1, r'''التواصل'''),
  LegalBlock(0, r'''ahmedmsamir8@gmail.com'''),
];
