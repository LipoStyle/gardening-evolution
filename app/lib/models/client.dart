import 'package:flutter/material.dart';

/// Χρώματα πελατών (ίδια με το design). Κάθε πελάτης παίρνει πάντα το ίδιο,
/// υπολογισμένο από το id του, ώστε να τον αναγνωρίζεις παντού.
const clientPalette = <Color>[
  Color(0xFF0F766E),
  Color(0xFFB45309),
  Color(0xFF7C3AED),
  Color(0xFFBE185D),
  Color(0xFF1D4ED8),
  Color(0xFF4D7C0F),
  Color(0xFF9A3412),
  Color(0xFF0E7490),
  Color(0xFF9D174D),
];

/// Κλειδί σύγκρισης ελληνικού κειμένου: πεζά, χωρίς τόνους, «ει»/«οι» = «ι»,
/// ώστε «Γαλαξείδι», «Γαλαξειδι » και «Γαλαξίδι» να θεωρούνται ίδια.
String normalizeGreek(String s) {
  const map = {
    'ά': 'α', 'έ': 'ε', 'ή': 'η', 'ί': 'ι', 'ό': 'ο', 'ύ': 'υ', 'ώ': 'ω',
    'ϊ': 'ι', 'ϋ': 'υ', 'ΐ': 'ι', 'ΰ': 'υ', 'ς': 'σ',
  };
  final lower = s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    buf.write(map[ch] ?? ch);
  }
  return buf.toString().replaceAll('ει', 'ι').replaceAll('οι', 'ι');
}

/// Οι μέρες αποθηκεύονται όπως στο site (Mon...Sun) και εμφανίζονται στα ελληνικά.
const dayCodes = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const dayLabels = ['Δευ', 'Τρι', 'Τετ', 'Πεμ', 'Παρ', 'Σαβ', 'Κυρ'];

/// Φύλο: τιμή στη βάση → ετικέτα.
const genders = {'male': 'Άνδρας', 'female': 'Γυναίκα'};

String _clean(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

class Client {
  Client({
    required this.id,
    required this.name,
    required this.surname,
    this.gender,
    this.mobile,
    this.city,
    this.subscription,
    this.maxVisits,
    this.preferredDays = const [],
    this.createdAt,
    this.startDate,
  });

  final String id;
  final String name;
  final String surname;
  final String? gender;
  final String? mobile;
  final String? city;
  final num? subscription;
  final int? maxVisits;
  final List<String> preferredDays;

  /// Πότε καταχωρήθηκε ο πελάτης (null αν η βάση δεν το έχει).
  final DateTime? createdAt;

  /// Έναρξη συνεργασίας, αν την έχεις γράψει (στήλη από το 010_client_start_date.sql).
  final DateTime? startDate;

  /// Από πότε μετράνε οι πληρωμές: η έναρξη συνεργασίας ή, αν λείπει, η καταχώρηση.
  DateTime? get billingSince => startDate ?? createdAt;

  factory Client.fromMap(Map<String, dynamic> m) {
    return Client(
      id: m['id'] as String,
      name: (m['name'] ?? '') as String,
      surname: (m['surname'] ?? '') as String,
      gender: m['gender'] as String?,
      mobile: m['mobile'] as String?,
      city: m['city'] as String?,
      subscription: m['subscription'] as num?,
      maxVisits: (m['max_visits'] as num?)?.toInt(),
      preferredDays: (m['preferred_days'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      createdAt: DateTime.tryParse('${m['created_at']}')?.toLocal(),
      startDate: DateTime.tryParse('${m['start_date']}'),
    );
  }

  String get fullName => _clean('$name $surname');

  /// Η πόλη όπως είναι γραμμένη, χωρίς περιττά κενά.
  String get cityLabel => _clean(city ?? '');

  /// Για σύγκριση/ομαδοποίηση πόλεων (δες normalizeGreek).
  String get cityKey => normalizeGreek(cityLabel);

  String get initials {
    final a = name.trim().isNotEmpty ? name.trim()[0] : '';
    final b = surname.trim().isNotEmpty ? surname.trim()[0] : '';
    final s = (a + b).toUpperCase();
    return s.isEmpty ? '?' : s;
  }

  Color get color {
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return clientPalette[h % clientPalette.length];
  }

  /// Τα πεδία που γράφονται στη βάση (ίδια μορφή με το site).
  Map<String, dynamic> toMap() => {
        'name': name,
        'surname': surname,
        'gender': gender,
        'mobile': mobile,
        'city': city,
        'subscription': subscription,
        'max_visits': maxVisits,
        'preferred_days': preferredDays,
      };

  /// Προτιμώμενες μέρες στα ελληνικά, π.χ. "Δευ, Τετ".
  String get preferredDaysLabel {
    if (preferredDays.isEmpty) return 'Οποιαδήποτε';
    return preferredDays.map((d) {
      final i = dayCodes.indexWhere((c) => c.toLowerCase() == d.toLowerCase());
      return i == -1 ? d : dayLabels[i];
    }).join(', ');
  }

  String get subscriptionLabel {
    final s = subscription;
    if (s == null) return '—';
    final v = s == s.roundToDouble() ? s.toInt().toString() : s.toStringAsFixed(2);
    return '$v€ / μήνα';
  }
}
