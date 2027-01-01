import 'package:flutter/material.dart';

import '../utils/format.dart';
import 'client.dart';

String? _s(Object? v) {
  final t = v?.toString().trim();
  return (t == null || t.isEmpty) ? null : t;
}

/// Όνομα αποθήκης από join: select('*, storages(name)')
String? _storageName(Map<String, dynamic> m) {
  final s = m['storages'];
  return s is Map ? _s(s['name']) : null;
}

class Storage {
  Storage({this.id, required this.name, this.notes});
  final String? id;
  final String name;
  final String? notes;

  factory Storage.fromMap(Map<String, dynamic> m) =>
      Storage(id: m['id'] as String, name: (m['name'] ?? '') as String, notes: _s(m['notes']));

  Map<String, dynamic> toMap() => {'name': name, 'notes': notes};
}

// ---------------------------------------------------------------- Εργαλεία

const toolStatuses = <String, String>{
  'ok': 'Λειτουργεί',
  'service': 'Θέλει σέρβις',
  'broken': 'Χαλασμένο',
};

class Tool {
  Tool({
    this.id,
    required this.name,
    this.model,
    this.purchaseDate,
    this.status = 'ok',
    this.storageId,
    this.storageName,
    this.notes,
  });

  final String? id;
  final String name;
  final String? model;
  final DateTime? purchaseDate;
  final String status;
  final String? storageId;
  final String? storageName;
  final String? notes;

  factory Tool.fromMap(Map<String, dynamic> m) => Tool(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        model: _s(m['model']),
        purchaseDate: parseDate(m['purchase_date']),
        status: (m['status'] ?? 'ok') as String,
        storageId: m['storage_id'] as String?,
        storageName: _storageName(m),
        notes: _s(m['notes']),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'model': model,
        'purchase_date': purchaseDate == null ? null : isoDate(purchaseDate!),
        'status': status,
        'storage_id': storageId,
        'notes': notes,
      };

  String get statusLabel => toolStatuses[status] ?? status;

  /// (κείμενο, φόντο) για το «χαπάκι» κατάστασης
  (Color, Color) get statusColors => switch (status) {
        'service' => (const Color(0xFF92400E), const Color(0xFFFDF0DF)),
        'broken' => (const Color(0xFFB42318), const Color(0xFFFDECEA)),
        _ => (const Color(0xFF2F6B3F), const Color(0xFFE7F0E8)),
      };
}

// ---------------------------------------------------------------- Φάρμακα

const remedyKinds = ['Μυκητοκτόνο', 'Εντομοκτόνο', 'Ζιζανιοκτόνο', 'Λίπασμα', 'Άλλο'];

class Remedy {
  Remedy({
    this.id,
    required this.name,
    this.activeIngredient,
    this.kind,
    this.dosage,
    this.quantity,
    this.expiryDate,
    this.storageId,
    this.storageName,
    this.notes,
  });

  final String? id;
  final String name;
  final String? activeIngredient;
  final String? kind;
  final String? dosage;
  final String? quantity;
  final DateTime? expiryDate;
  final String? storageId;
  final String? storageName;
  final String? notes;

  factory Remedy.fromMap(Map<String, dynamic> m) => Remedy(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        activeIngredient: _s(m['active_ingredient']),
        kind: _s(m['kind']),
        dosage: _s(m['dosage']),
        quantity: _s(m['quantity']),
        expiryDate: parseDate(m['expiry_date']),
        storageId: m['storage_id'] as String?,
        storageName: _storageName(m),
        notes: _s(m['notes']),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'active_ingredient': activeIngredient,
        'kind': kind,
        'dosage': dosage,
        'quantity': quantity,
        'expiry_date': expiryDate == null ? null : isoDate(expiryDate!),
        'storage_id': storageId,
        'notes': notes,
      };

  /// Μέρες μέχρι τη λήξη (0 = λήγει σήμερα, αρνητικό = έχει λήξει).
  int? get _daysLeft {
    final e = expiryDate;
    if (e == null) return null;
    final now = DateTime.now();
    return DateTime.utc(e.year, e.month, e.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  /// Έληξε: η ημέρα λήξης έχει περάσει. Τη μέρα που λήγει ισχύει ακόμα.
  bool get isExpired => (_daysLeft ?? 0) < 0;

  /// Λήγει μέσα στους επόμενους 3 μήνες.
  bool get expiresSoon {
    final d = _daysLeft;
    return d != null && d >= 0 && d <= 90;
  }
}

// ---------------------------------------------------------------- Δέντρα & Φυτά

/// Κατηγορίες δέντρων & φυτών (με τη σειρά που φαίνονται στα φίλτρα).
const plantKinds = [
  'Δέντρο', // καλλωπιστικό ή σκιάς (μουριά, δάφνη)
  'Οπωροφόρο', // δίνει καρπό (εσπεριδοειδή, ελιά, ροδιά, βερικοκιά)
  'Κωνοφόρο', // κυπαρίσσι, θούγια, πεύκο
  'Φοίνικας & κύκας',
  'Θάμνος',
  'Αναρριχώμενο',
  'Πολυετές ανθοφόρο', // ζει πάνω από 2 χρόνια, για το λουλούδι (σάλβια, γαρύφαλλο)
  'Μονοετές / εποχικό', // φυτεύεται κάθε σεζόν (πετούνια, βιόλα)
  'Αγρωστώδες', // διακοσμητικά «γρασίδια» (πεννισέτο, στίπα)
  'Αρωματικό', // δεντρολίβανο, λεβάντα, θυμάρι
  'Παχύφυτο & κάκτος',
  'Βολβώδες', // κάλλα, τουλίπα, αγαπάνθος
  'Εδαφοκάλυψη', // βίνκα, κισσός εδάφους
  'Χλοοτάπητας',
  'Άλλο',
];

class Plant {
  Plant({
    this.id,
    required this.name,
    this.scientificName,
    this.kind,
    this.pruneMonths = const [],
    this.pruning,
    this.watering,
    this.fertilizing,
    this.diseases,
    this.sunSoil,
    this.notes,
    this.photoUrl,
    this.photoCredit,
  });

  final String? id;
  final String name;
  final String? scientificName;
  final String? kind;
  final List<int> pruneMonths;
  final String? pruning;
  final String? watering;
  final String? fertilizing;
  final String? diseases;
  final String? sunSoil;
  final String? notes;

  /// Φωτογραφία: σύνδεσμος (https://…) ή αρχείο στη Supabase (storage:…).
  final String? photoUrl;

  /// Ποιος τράβηξε τη φωτογραφία και με ποια άδεια (για εικόνες από το διαδίκτυο).
  final String? photoCredit;

  factory Plant.fromMap(Map<String, dynamic> m) => Plant(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        scientificName: _s(m['scientific_name']),
        kind: _s(m['kind']),
        pruneMonths: ((m['prune_months'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        pruning: _s(m['pruning']),
        watering: _s(m['watering']),
        fertilizing: _s(m['fertilizing']),
        diseases: _s(m['diseases']),
        sunSoil: _s(m['sun_soil']),
        notes: _s(m['notes']),
        photoUrl: _s(m['photo_url']),
        photoCredit: _s(m['photo_credit']),
      );

  /// [withPhoto]: γράφει και τα πεδία φωτογραφίας. Μένει false όταν δεν
  /// αλλάζει τίποτα στη φωτογραφία, ώστε η αποθήκευση να δουλεύει
  /// ακόμη κι αν δεν έχει τρέξει το 007_plant_photos.sql.
  Map<String, dynamic> toMap({bool withPhoto = true}) => {
        if (withPhoto) 'photo_url': photoUrl,
        if (withPhoto) 'photo_credit': photoCredit,
        'name': name,
        'scientific_name': scientificName,
        'kind': kind,
        'prune_months': pruneMonths,
        'pruning': pruning,
        'watering': watering,
        'fertilizing': fertilizing,
        'diseases': diseases,
        'sun_soil': sunSoil,
        'notes': notes,
      };

  bool get pruneThisMonth => pruneMonths.contains(DateTime.now().month);
}

// ---------------------------------------------------------------- Ραντεβού

/// Κατάσταση ραντεβού: τιμή στη βάση → ετικέτα.
const appointmentStatuses = <String, String>{
  'scheduled': 'Προγραμματισμένο',
  'visited': 'Επισκέφθηκα',
  'postponed': 'Αναβλήθηκε',
  'cancelled': 'Ακυρώθηκε',
};

class Appointment {
  Appointment({
    this.id,
    required this.clientId,
    required this.startsAt,
    this.job,
    this.notes,
    this.status = 'scheduled',
    this.client,
  });

  final String? id;
  final String clientId;
  final DateTime startsAt;
  final String? job;
  final String? notes;
  final String status;
  final Client? client;

  bool get isScheduled => status == 'scheduled';
  bool get isActive => status == 'scheduled' || status == 'visited';
  String get statusLabel => appointmentStatuses[status] ?? status;

  /// (κείμενο, φόντο) για το «χαπάκι» κατάστασης
  (Color, Color) get statusColors => switch (status) {
        'visited' => (const Color(0xFF2F6B3F), const Color(0xFFE7F0E8)),
        'postponed' => (const Color(0xFF92400E), const Color(0xFFFDF0DF)),
        'cancelled' => (const Color(0xFFB42318), const Color(0xFFFDECEA)),
        _ => (const Color(0xFF3E453C), const Color(0xFFEEF0EB)),
      };

  /// Φορτώνεται με select('*, clients(*)')
  factory Appointment.fromMap(Map<String, dynamic> m) {
    final c = m['clients'];
    return Appointment(
      id: m['id'] as String,
      clientId: m['client_id'] as String,
      startsAt: DateTime.parse(m['starts_at'] as String).toLocal(),
      job: _s(m['job']),
      notes: _s(m['notes']),
      status: (m['status'] ?? 'scheduled') as String,
      client: c is Map<String, dynamic> ? Client.fromMap(c) : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'client_id': clientId,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'job': job,
        'notes': notes,
      };
}
