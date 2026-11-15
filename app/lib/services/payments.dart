import '../utils/format.dart' show parseMonthValue;
import '../widgets/common.dart' show db;
import 'visits.dart' show visitDateValue, visitMonthValue;

/// Ένας μήνας στο ιστορικό πληρωμών ενός πελάτη.
class PaymentMonth {
  PaymentMonth({
    this.id,
    required this.month,
    required this.monthValue,
    required this.paid,
    this.paymentDate,
  });

  /// null = δεν υπάρχει ακόμα γραμμή στη βάση (π.χ. τρέχων μήνας).
  final String? id;

  /// 1η μέρα του μήνα, για ταξινόμηση και εμφάνιση.
  final DateTime month;

  /// Ο μήνας όπως είναι γραμμένος στη βάση, π.χ. "November 2026".
  final String monthValue;
  final bool paid;

  /// Όπως το γράφει το site, π.χ. "15/11/26".
  final String? paymentDate;

  bool get isCurrent {
    final now = DateTime.now();
    return month.year == now.year && month.month == now.month;
  }
}

/// Όλοι οι μήνες με εγγραφή πληρωμής + ο τρέχων, από τον νεότερο στον παλαιότερο.
Future<List<PaymentMonth>> loadPaymentMonths(String clientId) async {
  final rows = await db.from('client_payments').select().eq('client_id', clientId);
  final now = DateTime.now();
  final current = DateTime(now.year, now.month);

  final byMonth = <DateTime, PaymentMonth>{};
  for (final r in rows) {
    final value = (r['month'] ?? '').toString();
    final created = DateTime.tryParse((r['created_at'] ?? '').toString())?.toLocal();
    final month = parseMonthValue(value) ??
        (created == null ? current : DateTime(created.year, created.month));
    final pm = PaymentMonth(
      id: r['id'] as String,
      month: month,
      monthValue: value,
      paid: r['paid'] == true,
      paymentDate: r['payment_date']?.toString(),
    );
    // Αν υπάρχουν δύο γραμμές για τον ίδιο μήνα, κρατάμε την πληρωμένη.
    final existing = byMonth[month];
    if (existing == null || (!existing.paid && pm.paid)) byMonth[month] = pm;
  }

  byMonth.putIfAbsent(
    current,
    () => PaymentMonth(month: current, monthValue: visitMonthValue(current), paid: false),
  );

  return byMonth.values.toList()..sort((a, b) => b.month.compareTo(a.month));
}

/// Σημειώνει τον μήνα ως πληρωμένο στη συγκεκριμένη ημερομηνία.
Future<void> markPaid(String clientId, PaymentMonth pm, DateTime date) async {
  final data = {'paid': true, 'payment_date': visitDateValue(date)};
  if (pm.id == null) {
    await db.from('client_payments').insert({
      ...data,
      'client_id': clientId,
      'month': pm.monthValue,
    });
  } else {
    await db.from('client_payments').update(data).eq('id', pm.id!);
  }
}

/// Αναίρεση: ο μήνας γίνεται ξανά απλήρωτος.
Future<void> markUnpaid(PaymentMonth pm) async {
  if (pm.id == null) return;
  await db.from('client_payments').update({'paid': false, 'payment_date': null}).eq('id', pm.id!);
}
