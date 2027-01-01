import '../models/client.dart';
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

  /// null = δεν υπάρχει ακόμα γραμμή στη βάση (μήνας που δεν πληρώθηκε).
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

/// Από αυτόν τον μήνα και μετά εμφανίζονται ΟΛΟΙ οι μήνες, πληρωμένοι ή όχι.
final paymentsStart = DateTime(2026, 11);

Future<List<PaymentMonth>> loadPaymentMonths(Client client) async {
  final rows = await db.from('client_payments').select().eq('client_id', client.id);
  return buildPaymentMonths(rows, clientSince: client.billingSince);
}

/// Όλοι οι μήνες του πελάτη, από τον νεότερο στον παλαιότερο.
///
/// Στη βάση γράφεται γραμμή μόνο όταν πληρωθεί ένας μήνας, άρα οι μήνες χωρίς
/// γραμμή συμπληρώνονται εδώ ως απλήρωτοι: από τον Νοέμβριο 2026 ή, για
/// νεότερους πελάτες, από την έναρξη της συνεργασίας ([clientSince]), μέχρι σήμερα.
List<PaymentMonth> buildPaymentMonths(
  List<Map<String, dynamic>> rows, {
  DateTime? clientSince,
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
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

  // Πρώτος μήνας: αν υπάρχει εγγραφή πριν την καταχώρηση του πελάτη, μετράει εκείνη.
  var start = paymentsStart;
  if (clientSince != null) {
    final since = DateTime(clientSince.year, clientSince.month);
    if (since.isAfter(start)) start = since;
  }
  for (final m in byMonth.keys) {
    if (m.isBefore(start) && !m.isBefore(paymentsStart)) start = m;
  }
  if (start.isAfter(current)) start = current;
  for (var m = start; !m.isAfter(current); m = DateTime(m.year, m.month + 1)) {
    byMonth.putIfAbsent(m, () => PaymentMonth(month: m, monthValue: visitMonthValue(m), paid: false));
  }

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
