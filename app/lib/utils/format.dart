// Βοηθητικά για ελληνικές ημερομηνίες, χωρίς εξωτερικά πακέτα.

const monthNames = [
  'Ιανουάριος', 'Φεβρουάριος', 'Μάρτιος', 'Απρίλιος', 'Μάιος', 'Ιούνιος',
  'Ιούλιος', 'Αύγουστος', 'Σεπτέμβριος', 'Οκτώβριος', 'Νοέμβριος', 'Δεκέμβριος',
];

const monthNamesGenitive = [
  'Ιανουαρίου', 'Φεβρουαρίου', 'Μαρτίου', 'Απριλίου', 'Μαΐου', 'Ιουνίου',
  'Ιουλίου', 'Αυγούστου', 'Σεπτεμβρίου', 'Οκτωβρίου', 'Νοεμβρίου', 'Δεκεμβρίου',
];

const monthShort = [
  'Ιαν', 'Φεβ', 'Μαρ', 'Απρ', 'Μάι', 'Ιουν', 'Ιουλ', 'Αυγ', 'Σεπ', 'Οκτ', 'Νοε', 'Δεκ',
];

/// Δευτέρα = 1 ... Κυριακή = 7 (όπως το DateTime.weekday).
const weekdayNames = ['Δευτέρα', 'Τρίτη', 'Τετάρτη', 'Πέμπτη', 'Παρασκευή', 'Σάββατο', 'Κυριακή'];
const weekdayShort = ['Δε', 'Τρ', 'Τε', 'Πε', 'Πα', 'Σα', 'Κυ'];

String two(int n) => n.toString().padLeft(2, '0');

/// 15/11/2026
String formatDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

/// 11/2026
String formatMonthYearShort(DateTime d) => '${two(d.month)}/${d.year}';

/// 09:30
String formatTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

/// Κυριακή 15 Νοεμβρίου
String formatDayTitle(DateTime d) =>
    '${weekdayNames[d.weekday - 1]} ${d.day} ${monthNamesGenitive[d.month - 1]}';

/// 2026-11-15 (για στήλες τύπου date στη βάση)
String isoDate(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

DateTime? parseDate(Object? v) => v == null ? null : DateTime.tryParse(v.toString());

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Μήνες κλαδέματος ως κείμενο: [2,3,4] → "Φεβ–Απρ", [1,6] → "Ιαν, Ιουν".
String formatMonths(List<int> months) {
  if (months.isEmpty) return '—';
  final m = [...months]..sort();
  final parts = <String>[];
  var start = m.first;
  var prev = m.first;
  void flush() {
    parts.add(start == prev
        ? monthShort[start - 1]
        : '${monthShort[start - 1]}–${monthShort[prev - 1]}');
  }

  for (final x in m.skip(1)) {
    if (x == prev + 1) {
      prev = x;
    } else {
      flush();
      start = x;
      prev = x;
    }
  }
  flush();
  return parts.join(', ');
}

const _monthsEnLower = ['january', 'february', 'march', 'april', 'may', 'june', 'july',
  'august', 'september', 'october', 'november', 'december'];

/// "November 2026" (ή "2026-11", "11/2026") → 1 Νοεμβρίου 2026.
DateTime? parseMonthValue(String value) {
  final v = value.trim().toLowerCase();
  final year = RegExp(r'\d{4}').firstMatch(v)?.group(0);
  if (year == null) return null;
  final y = int.parse(year);
  for (var i = 0; i < 12; i++) {
    if (v.contains(_monthsEnLower[i]) || v.contains(_monthsEnLower[i].substring(0, 3))) return DateTime(y, i + 1);
  }
  final nums = RegExp(r'\d+').allMatches(v).map((m) => int.parse(m.group(0)!)).toList();
  final m = nums.firstWhere((n) => n >= 1 && n <= 12, orElse: () => 0);
  return m == 0 ? null : DateTime(y, m);
}
