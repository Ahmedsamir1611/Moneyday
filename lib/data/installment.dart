/// An installment plan: one total, a number of payments, and the month the
/// first one falls due. The app works the rest out, so a plan is three numbers
/// he types and never a schedule he has to keep straight.
///
/// The money has to add up exactly: the last payment takes whatever is left
/// after the others, so twelve payments of a total that does not divide evenly
/// still sum to the total to the piaster. Nothing here rounds silently.
library;

/// One payment of a plan: which number it is, the month it falls in, the day,
/// and what it costs.
class InstallmentPayment {
  const InstallmentPayment({
    required this.number,
    required this.month,
    required this.day,
    required this.amount,
  });

  /// 1 for the first payment.
  final int number;

  /// The period it falls due in, `yyyy-MM`.
  final String month;

  /// The day of the month, already clamped to that month's length.
  final int day;

  final double amount;

  String get date => '$month-${day.toString().padLeft(2, '0')}';
}

class Installment {
  const Installment({
    required this.id,
    required this.name,
    required this.total,
    required this.count,
    required this.firstMonth,
    this.dueDay = 1,
    this.accountId = '',
    this.categoryId = '',
    this.paidMonths = const <String>[],
    this.paused = false,
  });

  final String id;
  final String name;

  /// What the whole thing costs, not one payment.
  final double total;

  /// How many payments. At least 2: one payment is a purchase, not a plan.
  final int count;

  /// The period the first payment falls due in, `yyyy-MM`.
  final String firstMonth;

  final int dueDay;
  final String accountId;
  final String categoryId;

  /// The periods already paid, the same shape a bill uses so one habit covers
  /// both: `yyyy-MM`.
  final List<String> paidMonths;

  final bool paused;

  /// What one payment costs, to the piaster, with the last one taking the
  /// remainder. `perPayment` is what the screen shows; `schedule` is the truth.
  double get perPayment => (total / count * 100).round() / 100;

  List<InstallmentPayment> get schedule {
    final List<InstallmentPayment> out = <InstallmentPayment>[];
    int y = int.tryParse(firstMonth.split('-').first) ?? DateTime.now().year;
    int m = int.tryParse(firstMonth.split('-').length > 1 ? firstMonth.split('-')[1] : '1') ?? 1;
    for (int i = 1; i <= count; i++) {
      final String month = '$y-${m.toString().padLeft(2, '0')}';
      final int lastDay = DateTime(y, m + 1, 0).day;
      final double amount = i == count
          ? ((total - perPayment * (count - 1)) * 100).round() / 100
          : perPayment;
      out.add(InstallmentPayment(
        number: i,
        month: month,
        day: dueDay.clamp(1, lastDay),
        amount: amount,
      ));
      m += 1;
      if (m > 12) {
        m = 1;
        y += 1;
      }
    }
    return out;
  }

  int get paidCount =>
      schedule.where((InstallmentPayment p) => paidMonths.contains(p.month)).length;

  double get paidAmount => schedule
      .where((InstallmentPayment p) => paidMonths.contains(p.month))
      .fold<double>(0, (double a, InstallmentPayment p) => a + p.amount);

  double get remaining => ((total - paidAmount) * 100).round() / 100;

  /// The first payment still unpaid, or null when the plan is finished.
  InstallmentPayment? next({String? fromMonth}) {
    for (final InstallmentPayment p in schedule) {
      if (paidMonths.contains(p.month)) continue;
      if (fromMonth != null && p.month.compareTo(fromMonth) < 0) continue;
      return p;
    }
    return null;
  }

  bool get done => paidCount >= count;

  /// The last period the plan runs into, `yyyy-MM`.
  String get lastMonth => schedule.isEmpty ? firstMonth : schedule.last.month;

  Installment copyWith({
    String? name,
    double? total,
    int? count,
    String? firstMonth,
    int? dueDay,
    String? accountId,
    String? categoryId,
    List<String>? paidMonths,
    bool? paused,
  }) =>
      Installment(
        id: id,
        name: name ?? this.name,
        total: total ?? this.total,
        count: count ?? this.count,
        firstMonth: firstMonth ?? this.firstMonth,
        dueDay: dueDay ?? this.dueDay,
        accountId: accountId ?? this.accountId,
        categoryId: categoryId ?? this.categoryId,
        paidMonths: paidMonths ?? this.paidMonths,
        paused: paused ?? this.paused,
      );

  /// Marks one payment paid. Paying the same month twice is the same as paying
  /// it once, and the list stays in order so a reload cannot reorder it.
  Installment payMonth(String month) {
    final Set<String> paid = <String>{...paidMonths, month};
    final List<String> sorted = paid.toList()..sort();
    return copyWith(paidMonths: sorted);
  }

  /// Takes a payment back. Un-paying is a correction, not a delete: the plan
  /// keeps its shape and only that month is unpaid again.
  Installment unpayMonth(String month) =>
      copyWith(paidMonths: <String>[for (final String m in paidMonths) if (m != month) m]);

  /// What is wrong with the three numbers he typed, or empty when nothing is.
  /// The sheet shows this instead of saving something that cannot be a plan.
  String validate() {
    if (name.trim().isEmpty) return 'name';
    if (total <= 0) return 'total';
    if (count < 2) return 'count';
    if (!RegExp(r'^\d{4}-\d{2}$').hasMatch(firstMonth)) return 'first';
    if (dueDay < 1 || dueDay > 31) return 'day';
    return '';
  }
}
