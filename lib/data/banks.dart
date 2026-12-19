/// The banks the add-account sheet offers, and the mark each one carries.
///
/// A bank gets a real logo only when its own site published a clean asset for
/// its own name and it holds up at phone size. Everything else gets a monogram
/// of its initial, which is honest and never a wrong image. [asset] is empty on
/// a monogram.
class Bank {
  const Bank(this.id, this.en, this.ar, {this.asset = '', this.wallet = false});
  final String id;
  final String en;
  final String ar;
  final String asset;

  /// A wallet rather than a bank. The picker keeps them in their own section,
  /// because a man looking for Telda should not have to read thirteen banks to
  /// find it.
  final bool wallet;

  String name(bool useAr) => useAr && ar.isNotEmpty ? ar : en;

  /// The letter the monogram shows.
  String get initial => en.isEmpty ? '?' : en.substring(0, 1).toUpperCase();
}

/// Egyptian banks first, then the internationals a phone here is likely to hold.
const List<Bank> kBanks = <Bank>[
  // Wallets first in the list, so the picker can take the wallets it finds and
  // keep the banks in the order below.
  Bank(
    'telda',
    'Telda',
    'تيلدا',
    asset: 'assets/banks/telda.png',
    wallet: true,
  ),
  Bank(
    'vodafonecash',
    'Vodafone Cash',
    'فودافون كاش',
    asset: 'assets/banks/vodafonecash.png',
    wallet: true,
  ),
  Bank('cib', 'CIB', 'بنك CIB', asset: 'assets/banks/cib.png'),
  Bank(
    'nbe',
    'National Bank of Egypt',
    'البنك الأهلي المصري',
    asset: 'assets/banks/nbe.png',
  ),
  Bank(
    'banquemisr',
    'Banque Misr',
    'بنك مصر',
    asset: 'assets/banks/banquemisr.png',
  ),
  Bank(
    'banqueducaire',
    'Banque du Caire',
    'بنك القاهرة',
    asset: 'assets/banks/banqueducaire.png',
  ),
  Bank('qnb', 'QNB Alahli', 'QNB الأهلي', asset: 'assets/banks/qnb.png'),
  Bank(
    'alexbank',
    'AlexBank',
    'بنك الإسكندرية',
    asset: 'assets/banks/alexbank.png',
  ),
  Bank(
    'aaib',
    'Arab African International Bank',
    'البنك العربي الأفريقي الدولي',
    asset: 'assets/banks/aaib.png',
  ),
  Bank(
    'faisal',
    'Faisal Islamic Bank',
    'بنك فيصل الإسلامي',
    asset: 'assets/banks/faisal.png',
  ),
  Bank(
    'creditagricole',
    'Crédit Agricole Egypt',
    'كريدي أجريكول مصر',
    asset: 'assets/banks/creditagricole.png',
  ),
  Bank(
    'emiratesnbd',
    'Emirates NBD',
    'بنك الإمارات دبي الوطني',
    asset: 'assets/banks/emiratesnbd.png',
  ),
  Bank('adib', 'ADIB', 'مصرف أبو ظبي الإسلامي', asset: 'assets/banks/adib.png'),
  Bank('hsbc', 'HSBC', 'HSBC', asset: 'assets/banks/hsbc.png'),
  Bank('barclays', 'Barclays', 'باركليز', asset: 'assets/banks/barclays.png'),
  Bank(
    'bofa',
    'Bank of America',
    'بنك أوف أمريكا',
    asset: 'assets/banks/bofa.png',
  ),
  Bank('citi', 'Citi', 'سيتي بنك', asset: 'assets/banks/citi.png'),
  Bank(
    'sc',
    'Standard Chartered',
    'ستاندرد تشارترد',
    asset: 'assets/banks/sc.png',
  ),
  Bank(
    'deutsche',
    'Deutsche Bank',
    'دويتشه بنك',
    asset: 'assets/banks/deutsche.png',
  ),
  Bank('chase', 'Chase', 'تشيس', asset: 'assets/banks/chase.png'),
  Bank('revolut', 'Revolut', 'ريفولت'),
  Bank('wise', 'Wise', 'وايز', asset: 'assets/banks/wise.png'),
];
