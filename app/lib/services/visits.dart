import '../models/inventory.dart';
import '../utils/format.dart';
import '../widgets/common.dart' show db;

// ---------------------------------------------------------------------------
// Μορφή αποθήκευσης στον πίνακα client_visits, ίδια με του site.
// Αν το site γράφει τον μήνα ή τις ημερομηνίες διαφορετικά, αλλάζεις ΜΟΝΟ
// αυτές τις δύο συναρτήσεις.
// ---------------------------------------------------------------------------

/// Τιμή της στήλης `month`, όπως τη γράφει το site: "November 2026".
String visitMonthValue(DateTime d) => '${_monthNamesEnCap[d.month - 1]} ${d.year}';

/// Τιμή μέσα στο `completed_dates`, όπως τη γράφει το site: "19/11/26".
String visitDateValue(DateTime d) =>
    '${two(d.day)}/${two(d.month)}/${two(d.year % 100)}';

const _monthNamesEnCap = ['January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'];

const _monthsEn = ['january', 'february', 'march', 'april', 'may', 'june', 'july',
  'august', 'september', 'october', 'november', 'december'];
const _monthsEl = ['ιανουάριος', 'φεβρουάριος', 'μάρτιος', 'απρίλιος', 'μάιος', 'ιούνιος',
  'ιούλιος', 'αύγουστος', 'σεπτέμβριος', 'οκτώβριος', 'νοέμβριος', 'δεκέμβριος'];

/// Αν η τιμή `month` μιας γραμμής αντιστοιχεί στον μήνα της ημερομηνίας d.
/// Δέχεται τις συνηθισμένες μορφές (2026-11, 11/2026, November 2026 κ.λπ.),
/// ώστε να βρίσκει και γραμμές που έγραψε το site.
bool isSameMonthValue(Object? value, DateTime d) {
  if (value == null) return false;
  final v = value.toString().trim().toLowerCase();
  final y = d.year.toString();
  final m = d.month;
  final mm = two(m);
  if ({'$y-$mm', '$y-$m', '$mm/$y', '$m/$y', '$mm-$y', '$y/$mm'}.contains(v)) return true;
  final hasName = v.contains(_monthsEn[m - 1]) || v.contains(_monthsEl[m - 1]);
  return hasName && (v.contains(y) || !RegExp(r'\d{4}').hasMatch(v));
}

/// Βρίσκει τη γραμμή client_visits του πελάτη για τον μήνα της d (ή null).
Future<Map<String, dynamic>?> _visitRow(String clientId, DateTime d) async {
  final rows = await db.from('client_visits').select().eq('client_id', clientId);
  for (final r in rows) {
    if (isSameMonthValue(r['month'], d)) return r;
  }
  return null;
}

/// Προσθέτει την ημέρα στις ολοκληρωμένες επισκέψεις του μήνα (π.χ. 0/4 → 1/4).
/// Με allowDuplicate: true μετράει και δεύτερη επίσκεψη την ίδια μέρα
/// (για τη χειροκίνητη καταγραφή από την οθόνη Επισκέψεις).
Future<void> addCompletedVisit(String clientId, DateTime d, {bool allowDuplicate = false}) async {
  final value = visitDateValue(d);
  final row = await _visitRow(clientId, d);
  if (row == null) {
    await db.from('client_visits').insert({
      'client_id': clientId,
      'month': visitMonthValue(d),
      'completed_dates': [value],
    });
    return;
  }
  final dates = [...((row['completed_dates'] as List?) ?? const []).map((e) => e.toString())];
  if (!allowDuplicate && dates.contains(value)) return; // ήδη μετρημένη
  dates.add(value);
  await db.from('client_visits').update({'completed_dates': dates}).eq('id', row['id'] as String);
}

/// Αφαιρεί την ημέρα (για «Αναίρεση»).
Future<void> removeCompletedVisit(String clientId, DateTime d) async {
  final row = await _visitRow(clientId, d);
  if (row == null) return;
  final value = visitDateValue(d);
  final dates = [...((row['completed_dates'] as List?) ?? const []).map((e) => e.toString())]
    ..remove(value);
  await db.from('client_visits').update({'completed_dates': dates}).eq('id', row['id'] as String);
}

// ---------------------------------------------------------------------------
// Ενέργειες πάνω σε ένα ραντεβού
// ---------------------------------------------------------------------------

Future<void> _setStatus(Appointment a, String status) async {
  await db.from('appointments').update({'status': status}).eq('id', a.id!);
}

/// Επισκέφθηκα: σημαδεύει το ραντεβού και μετράει την επίσκεψη στον μήνα.
Future<void> markVisited(Appointment a) async {
  await addCompletedVisit(a.clientId, a.startsAt);
  await _setStatus(a, 'visited');
}

/// Ακυρώθηκε.
Future<void> markCancelled(Appointment a) => _setStatus(a, 'cancelled');

/// Αναβλήθηκε: το παλιό μένει ως «Αναβλήθηκε» και φτιάχνεται νέο ραντεβού
/// στη νέα ημερομηνία, με την ίδια δουλειά και σημειώσεις.
/// Αν η νέα μέρα είναι νωρίτερα δεν είναι αναβολή: απλώς αλλάζει η ώρα του
/// ραντεβού, ώστε να μη δείχνει ο πελάτης ότι επείγει.
Future<void> postpone(Appointment a, DateTime newStart) async {
  if (newStart.isBefore(a.startsAt) && !sameDay(newStart, a.startsAt)) {
    await db
        .from('appointments')
        .update({'starts_at': newStart.toUtc().toIso8601String()}).eq('id', a.id!);
    return;
  }
  await db.from('appointments').insert(
        Appointment(clientId: a.clientId, startsAt: newStart, job: a.job, notes: a.notes).toMap(),
      );
  await _setStatus(a, 'postponed');
}

/// Αναίρεση: επιστρέφει το ραντεβού σε «Προγραμματισμένο».
/// Αν είχε μετρηθεί επίσκεψη, την αφαιρεί κιόλας.
Future<void> undoStatus(Appointment a) async {
  if (a.status == 'visited') await removeCompletedVisit(a.clientId, a.startsAt);
  await _setStatus(a, 'scheduled');
}

// ---------------------------------------------------------------------------
// Οθόνη Επισκέψεις: ιστορικό ανά μήνα και χειροκίνητες διορθώσεις
// ---------------------------------------------------------------------------

class VisitMonth {
  VisitMonth({this.id, required this.month, required this.monthValue, required this.dates});

  /// null = δεν υπάρχει ακόμα γραμμή στη βάση (π.χ. τρέχων μήνας χωρίς επισκέψεις).
  final String? id;
  final DateTime month;
  final String monthValue;

  /// Όπως είναι στη βάση, π.χ. ["29/10/26", "29/10/26"].
  final List<String> dates;

  bool get isCurrent {
    final now = DateTime.now();
    return month.year == now.year && month.month == now.month;
  }
}

/// "29/10/26" → DateTime (για ταξινόμηση). null αν δεν αναγνωρίζεται.
DateTime? parseVisitDate(String v) {
  final p = v.trim().split('/');
  if (p.length != 3) return DateTime.tryParse(v);
  final d = int.tryParse(p[0]), m = int.tryParse(p[1]), y = int.tryParse(p[2]);
  if (d == null || m == null || y == null) return null;
  return DateTime(y < 100 ? 2000 + y : y, m, d);
}

/// Όλοι οι μήνες με επισκέψεις + ο τρέχων, από τον νεότερο στον παλαιότερο.
Future<List<VisitMonth>> loadVisitMonths(String clientId) async {
  final rows = await db.from('client_visits').select().eq('client_id', clientId);
  final now = DateTime.now();
  final current = DateTime(now.year, now.month);
  final byMonth = <DateTime, VisitMonth>{};
  for (final r in rows) {
    final value = (r['month'] ?? '').toString();
    final month = parseMonthValue(value) ?? current;
    final dates = [...((r['completed_dates'] as List?) ?? const []).map((e) => e.toString())]
      ..sort((a, b) => (parseVisitDate(a) ?? DateTime(0)).compareTo(parseVisitDate(b) ?? DateTime(0)));
    final existing = byMonth[month];
    // Αν υπάρχουν δύο γραμμές για τον ίδιο μήνα, κρατάμε αυτή με τις περισσότερες επισκέψεις.
    if (existing == null || dates.length > existing.dates.length) {
      byMonth[month] = VisitMonth(id: r['id'] as String, month: month, monthValue: value, dates: dates);
    }
  }
  byMonth.putIfAbsent(
    current,
    () => VisitMonth(month: current, monthValue: visitMonthValue(current), dates: const []),
  );
  return byMonth.values.toList()..sort((a, b) => b.month.compareTo(a.month));
}

/// Σβήνει μία καταγραφή επίσκεψης (μία φορά, ακόμα κι αν η ίδια μέρα υπάρχει δύο φορές).
Future<void> removeVisitDate(VisitMonth vm, String date) async {
  if (vm.id == null) return;
  final dates = [...vm.dates]..remove(date);
  await db.from('client_visits').update({'completed_dates': dates}).eq('id', vm.id!);
}
