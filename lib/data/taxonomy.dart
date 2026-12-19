/// The category tree, exactly as the web app he approved ships it: 15 main
/// categories, each with its sub-categories under it. Ids are the web app's,
/// so an entry made here and one made there land in the same row, and the
/// Arabic is the corrected Arabic from that build, not a second list.
///
/// A main category has no parent; a sub-category names its parent's id.
library;

class CatSeed {
  const CatSeed(this.id, this.en, this.ar, this.icon, [this.parent = '']);
  final String id;
  final String en;
  final String ar;
  final String icon;
  final String parent;

  bool get isMain => parent.isEmpty;
}

/// Main category, then its sub-categories, in the order the web app shows.
const List<CatSeed> kCategoryTree = <CatSeed>[
  // Food
  CatSeed('food', 'Food', 'الأكل', 'dining'),
  CatSeed('groceries', 'Groceries', 'بقالة', 'cart', 'food'),
  CatSeed('restaurants', 'Restaurants', 'مطاعم', 'dining', 'food'),
  CatSeed('coffee', 'Coffee', 'قهوة', 'coffee', 'food'),
  CatSeed('delivery', 'Delivery', 'دليفري', 'takeaway', 'food'),
  CatSeed('bakery', 'Bakery', 'فرن وعيش', 'basket', 'food'),
  CatSeed('butcher', 'Butcher', 'لحمة وجزارة', 'flame', 'food'),
  CatSeed('produce', 'Fruit and veg', 'خضار وفاكهة', 'basket', 'food'),
  CatSeed('snacks', 'Snacks and sweets', 'سناكس وحلويات', 'cart', 'food'),
  // Home
  CatSeed('home', 'Home', 'البيت', 'house'),
  CatSeed('rent', 'Rent', 'إيجار', 'house', 'home'),
  CatSeed('electricity', 'Electricity', 'كهربا', 'bolt', 'home'),
  CatSeed('water', 'Water', 'مياه', 'droplet', 'home'),
  CatSeed('gas', 'Gas', 'غاز', 'flame', 'home'),
  CatSeed('internet', 'Internet', 'إنترنت', 'globe', 'home'),
  CatSeed('mobile', 'Mobile', 'موبايل', 'phone', 'home'),
  CatSeed('supplies', 'Home supplies', 'مستلزمات البيت', 'spray', 'home'),
  CatSeed('repairs', 'Repairs', 'صيانة', 'gear', 'home'),
  CatSeed('furniture', 'Furniture', 'أثاث', 'sofa', 'home'),
  CatSeed('home-cleaning', 'Cleaning help', 'تنظيف', 'spray', 'home'),
  CatSeed('building', 'Building fees', 'مصاريف عمارة', 'receipt', 'home'),
  // Transport
  CatSeed('transport', 'Transport', 'المواصلات', 'car'),
  CatSeed('fuel', 'Fuel', 'بنزين', 'fuel', 'transport'),
  CatSeed('taxi', 'Taxi and ride-hailing', 'تاكسي وأوبر', 'car', 'transport'),
  CatSeed('transit', 'Metro and bus', 'مترو وأتوبيس', 'bus', 'transport'),
  CatSeed('car', 'Car maintenance', 'صيانة العربية', 'car', 'transport'),
  CatSeed('parking', 'Parking', 'انتظار', 'parking', 'transport'),
  CatSeed(
    'car-insurance',
    'Car insurance',
    'تأمين العربية',
    'shield',
    'transport',
  ),
  CatSeed('car-license', 'Car licence', 'رخصة وترخيص', 'card', 'transport'),
  CatSeed('tolls', 'Tolls', 'كوبري ومحاور', 'receipt', 'transport'),
  // Health
  CatSeed('health', 'Health', 'الصحة', 'pill'),
  CatSeed('pharmacy', 'Pharmacy', 'صيدلية', 'pill', 'health'),
  CatSeed('doctor', 'Doctor', 'دكتور', 'heartpulse', 'health'),
  CatSeed('dentist', 'Dentist', 'أسنان', 'tooth', 'health'),
  CatSeed('gym', 'Gym', 'جيم', 'dumbbell', 'health'),
  CatSeed('insurance', 'Health insurance', 'تأمين صحي', 'shield', 'health'),
  CatSeed('lab', 'Labs and scans', 'تحاليل وأشعة', 'droplet', 'health'),
  CatSeed('hospital', 'Hospital', 'مستشفى', 'heartpulse', 'health'),
  CatSeed('therapy', 'Therapy', 'علاج نفسي', 'heart', 'health'),
  CatSeed('glasses', 'Glasses', 'نضارة', 'sparkle', 'health'),
  // Personal
  CatSeed('personal', 'Personal', 'شخصي', 'shirt'),
  CatSeed('clothing', 'Clothing', 'هدوم', 'shirt', 'personal'),
  CatSeed('shoes', 'Shoes', 'جزم', 'shoe', 'personal'),
  CatSeed('care', 'Personal care', 'حلاقة وعناية', 'scissors', 'personal'),
  CatSeed('laundry', 'Laundry', 'غسيل', 'basket', 'personal'),
  CatSeed('perfume', 'Perfume', 'برفان', 'spray', 'personal'),
  CatSeed('cosmetics', 'Cosmetics', 'مستحضرات تجميل', 'sparkle', 'personal'),
  CatSeed('spa', 'Massage and spa', 'مساج وسبا', 'heart', 'personal'),
  // Family and social
  CatSeed('family', 'Family and social', 'العيلة والمناسبات', 'people'),
  CatSeed(
    'family-support',
    'Family support',
    'مصاريف العيلة',
    'people',
    'family',
  ),
  CatSeed('gifts', 'Gifts', 'هدايا', 'gift', 'family'),
  CatSeed('weddings', 'Weddings', 'أفراح', 'ring', 'family'),
  CatSeed('charity', 'Charity and zakat', 'صدقة وزكاة', 'heart', 'family'),
  CatSeed('kids', 'Kids', 'العيال', 'teddy', 'family'),
  CatSeed('kids-school', 'School fees', 'مصاريف مدرسة', 'book', 'family'),
  CatSeed('babysitter', 'Babysitter', 'جليس أطفال', 'people', 'family'),
  // Shopping
  CatSeed('shopping', 'Shopping', 'تسوق', 'cart'),
  CatSeed('electronics', 'Electronics', 'إلكترونيات', 'laptop', 'shopping'),
  CatSeed('appliances', 'Home appliances', 'أجهزة بيت', 'box', 'shopping'),
  CatSeed('phones', 'Phones', 'موبايل جديد', 'phone', 'shopping'),
  CatSeed('games', 'Games', 'ألعاب', 'sparkle', 'shopping'),
  CatSeed('jewelry', 'Jewellery', 'مجوهرات', 'ring', 'shopping'),
  CatSeed('online', 'Online orders', 'أونلاين', 'globe', 'shopping'),
  // Education
  CatSeed('study', 'Education', 'تعليم', 'book'),
  CatSeed('tuition', 'Tuition', 'مصاريف دراسة', 'book', 'study'),
  CatSeed('courses', 'Courses', 'كورسات', 'book', 'study'),
  CatSeed('books', 'Books', 'كتب', 'book', 'study'),
  CatSeed(
    'school-supplies',
    'School supplies',
    'أدوات مدرسية',
    'basket',
    'study',
  ),
  CatSeed(
    'exams',
    'Exams and certificates',
    'امتحانات وشهادات',
    'receipt',
    'study',
  ),
  CatSeed('education', 'Education', 'تعليم', 'cap', 'study'),
  // Travel
  CatSeed('trips', 'Travel', 'سفر', 'suitcase'),
  CatSeed('flights', 'Flights', 'طيران', 'plane', 'trips'),
  CatSeed('hotels', 'Hotels', 'فنادق', 'house', 'trips'),
  CatSeed('visa', 'Visa and passport', 'فيزا وباسبور', 'card', 'trips'),
  CatSeed('travel', 'Travel', 'سفر', 'suitcase', 'trips'),
  CatSeed('trip-food', 'Food on the trip', 'أكل في السفر', 'dining', 'trips'),
  // Work
  CatSeed('work', 'Work', 'الشغل', 'gear'),
  CatSeed('tools', 'Tools', 'أدوات شغل', 'gear', 'work'),
  CatSeed('office', 'Office', 'مكتب ومستلزمات', 'briefcase', 'work'),
  CatSeed('coworking', 'Workspace', 'مساحة عمل', 'house', 'work'),
  CatSeed('marketing', 'Marketing', 'تسويق وإعلانات', 'chart', 'work'),
  CatSeed('work-license', 'Licences', 'تراخيص', 'receipt', 'work'),
  // Money and banks
  CatSeed('money', 'Money and banks', 'فلوس وبنوك', 'bank'),
  CatSeed('fees', 'Bank fees', 'مصاريف بنك', 'receipt', 'money'),
  CatSeed('taxes', 'Taxes', 'ضرايب', 'bank', 'money'),
  CatSeed('savings', 'Savings', 'توفير', 'coins', 'money'),
  CatSeed('debt', 'Debt payment', 'سداد دين', 'card', 'money'),
  CatSeed('cash-withdrawal', 'Cash withdrawal', 'سحب كاش', 'box', 'money'),
  CatSeed('transfer-out', 'Transfer', 'تحويل', 'return', 'money'),
  CatSeed('insurance-general', 'Insurance', 'تأمين', 'shield', 'money'),
  CatSeed('gold', 'Gold', 'ذهب', 'coins', 'money'),
  // Installments
  CatSeed('installments', 'Installments', 'أقساط', 'card'),
  CatSeed('inst-car', 'Car installment', 'قسط عربية', 'car', 'installments'),
  CatSeed(
    'inst-mobile',
    'Mobile installment',
    'قسط موبايل',
    'phone',
    'installments',
  ),
  CatSeed(
    'inst-phone',
    'Phone installment',
    'قسط تليفون',
    'phone',
    'installments',
  ),
  CatSeed(
    'inst-furniture',
    'Furniture installment',
    'قسط أثاث',
    'sofa',
    'installments',
  ),
  CatSeed(
    'inst-appliance',
    'Appliance installment',
    'قسط أجهزة',
    'box',
    'installments',
  ),
  CatSeed(
    'inst-tv',
    'TV and electronics installment',
    'قسط إلكترونيات',
    'laptop',
    'installments',
  ),
  CatSeed(
    'inst-education',
    'Education installment',
    'قسط تعليم',
    'book',
    'installments',
  ),
  CatSeed(
    'inst-other',
    'Other installment',
    'قسط تاني',
    'receipt',
    'installments',
  ),
  // Pets
  CatSeed('pets', 'Pets', 'حيوانات', 'teddy'),
  CatSeed('pet-food', 'Pet food', 'أكل حيوانات', 'basket', 'pets'),
  CatSeed('vet', 'Vet', 'دكتور بيطري', 'heartpulse', 'pets'),
  CatSeed('pet-supplies', 'Pet supplies', 'مستلزمات حيوانات', 'teddy', 'pets'),
  // Life
  CatSeed('life', 'Life', 'الحياة', 'receipt'),
  CatSeed('subscriptions', 'Subscriptions', 'اشتراكات', 'repeat', 'life'),
  CatSeed('entertainment', 'Entertainment', 'ترفيه', 'film', 'life'),
  CatSeed('hobbies', 'Hobbies', 'هوايات', 'sparkle', 'life'),
  CatSeed('other', 'Other', 'أخرى', 'box', 'life'),
  // Income
  CatSeed('income', 'Income', 'الدخل', 'briefcase'),
  CatSeed('salary', 'Salary', 'المرتب', 'briefcase', 'income'),
  CatSeed('freelance', 'Freelance', 'شغل حر', 'laptop', 'income'),
  CatSeed('bonus', 'Bonus', 'بونص', 'sparkle', 'income'),
  CatSeed('investment', 'Investment', 'استثمار', 'chart', 'income'),
  CatSeed('gift-in', 'Gift received', 'هدية جاتلي', 'envelope', 'income'),
  CatSeed('refund', 'Refund', 'مبلغ رجع', 'return', 'income'),
  CatSeed('other-income', 'Other income', 'دخل تاني', 'plus', 'income'),
  CatSeed('transfer-in', 'Transfer', 'تحويل', 'return', 'income'),
  CatSeed('rent-in', 'Rent received', 'إيجار عقار', 'house', 'income'),
  CatSeed('dividends', 'Dividends', 'أرباح وأسهم', 'chart', 'income'),
  CatSeed('side-hustle', 'Side project', 'مشروع صغير', 'briefcase', 'income'),
];

/// The five flat categories the first build shipped, mapped onto the tree so
/// his stored entries and budgets keep pointing at a real row.
const Map<String, String> kLegacyCategoryMap = <String, String>{
  'c1': 'groceries',
  'c2': 'restaurants',
  'c3': 'taxi',
  'c4': 'rent',
  'c5': 'pharmacy',
  'c6': 'salary',
  'c7': 'freelance',
  'c8': 'gift-in',
  'c9': 'bonus',
};

/// A category he made himself before the tree existed has no parent. It goes
/// under Life, which is the tree's own catch-all, rather than being dropped.
const String kLegacyCustomParent = 'life';
