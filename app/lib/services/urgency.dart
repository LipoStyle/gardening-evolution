import '../models/inventory.dart';
import '../widgets/common.dart' show db;
import 'visits.dart';

/// Πόσο επείγει να πάμε σε έναν πελάτη.
enum Urgency {
  /// Καμία αναβολή σε εκκρεμότητα.
  ok,

  /// Αναβλήθηκε επίσκεψη και δεν έχουμε πάει ακόμα.
  postponed,

  /// Πέρασαν [urgentAfterDays] μέρες από την πρώτη αναβολή και δεν έχουμε πάει.
  urgent,
}

/// Μετά από πόσες μέρες το πορτοκαλί γίνεται κόκκινο.
const urgentAfterDays = 5;

/// Υπολογίζει το χρώμα ενός πελάτη.
///
/// [postponed]: οι αρχικές ημερομηνίες των ραντεβού που αναβλήθηκαν.
/// [visits]: οι μέρες που έγινε επίσκεψη. Μια επίσκεψη την ίδια μέρα ή
/// αργότερα «κλείνει» την αναβολή. Το μέτρημα ξεκινά από την παλιότερη
/// αναβολή που μένει ανοιχτή, όσες φορές κι αν μεταφέρθηκε μετά.
Urgency urgencyOf({
  required Iterable<DateTime> postponed,
  required Iterable<DateTime> visits,
  required DateTime today,
}) {
  // Σε UTC, ώστε η αλλαγή ώρας να μη χαλάει τη διαφορά ημερών.
  DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  DateTime? lastVisit;
  for (final v in visits.map(day)) {
    if (lastVisit == null || v.isAfter(lastVisit)) lastVisit = v;
  }
  DateTime? first;
  for (final p in postponed.map(day)) {
    if (lastVisit != null && !lastVisit.isBefore(p)) continue;
    if (first == null || p.isBefore(first)) first = p;
  }
  if (first == null) return Urgency.ok;
  return day(today).difference(first).inDays >= urgentAfterDays ? Urgency.urgent : Urgency.postponed;
}

/// Οι πελάτες με αναβολή σε εκκρεμότητα. Όποιος λείπει από το map είναι εντάξει.
Future<Map<String, Urgency>> loadUrgencies() async {
  final rows = await db
      .from('appointments')
      .select('id, client_id, starts_at, status')
      .eq('status', 'postponed')
      .order('starts_at', ascending: false);
  final postponed = <String, List<DateTime>>{};
  for (final a in rows.map(Appointment.fromMap)) {
    postponed.putIfAbsent(a.clientId, () => []).add(a.startsAt);
  }
  if (postponed.isEmpty) return const {};

  // Το client_visits έχει και τις επισκέψεις από το ημερολόγιο και τις χειροκίνητες.
  final visitRows = await db
      .from('client_visits')
      .select('client_id, completed_dates')
      .inFilter('client_id', postponed.keys.toList());
  final visits = <String, List<DateTime>>{};
  for (final r in visitRows) {
    visits.putIfAbsent(r['client_id'] as String, () => []).addAll([
      for (final v in (r['completed_dates'] as List?) ?? const []) ?parseVisitDate(v.toString()),
    ]);
  }

  final today = DateTime.now();
  return {
    for (final e in postponed.entries)
      e.key: urgencyOf(postponed: e.value, visits: visits[e.key] ?? const [], today: today),
  };
}
