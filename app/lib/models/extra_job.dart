import 'package:flutter/material.dart';

import '../widgets/common.dart' show db;

/// Χρώμα των «Έξτρα» στο ημερολόγιο (τελίτσες και κάρτες).
const extraColor = Color(0xFFA16207);

const extraStatuses = <String, String>{
  'scheduled': 'Προγραμματισμένο',
  'done': 'Έγινε',
  'cancelled': 'Ακυρώθηκε',
};

/// Μια «έξτρα» δουλειά: πελάτης μιας φοράς, χωρίς συνδρομή.
class ExtraJob {
  ExtraJob({
    this.id,
    required this.customerName,
    this.mobile,
    this.location,
    this.job,
    this.notes,
    this.price,
    required this.scheduledAt,
    this.status = 'scheduled',
  });

  final String? id;
  final String customerName;
  final String? mobile;
  final String? location;
  final String? job;
  final String? notes;
  final num? price;
  final DateTime scheduledAt;
  final String status;

  static String? _s(Object? v) {
    final t = v?.toString().trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  factory ExtraJob.fromMap(Map<String, dynamic> m) => ExtraJob(
        id: m['id'] as String,
        customerName: (m['customer_name'] ?? '') as String,
        mobile: _s(m['mobile']),
        location: _s(m['location']),
        job: _s(m['job']),
        notes: _s(m['notes']),
        price: m['price'] as num?,
        scheduledAt: DateTime.parse(m['scheduled_at'] as String).toLocal(),
        status: (m['status'] ?? 'scheduled') as String,
      );

  Map<String, dynamic> toMap() => {
        'customer_name': customerName,
        'mobile': mobile,
        'location': location,
        'job': job,
        'notes': notes,
        'price': price,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'status': status,
      };

  bool get isScheduled => status == 'scheduled';
  bool get isActive => status != 'cancelled';
  String get statusLabel => extraStatuses[status] ?? status;

  String? get priceLabel {
    final p = price;
    if (p == null) return null;
    return '€${p == p.roundToDouble() ? p.toInt() : p.toStringAsFixed(2)}';
  }

  /// (κείμενο, φόντο) για το «χαπάκι» κατάστασης
  (Color, Color) get statusColors => switch (status) {
        'done' => (const Color(0xFF2F6B3F), const Color(0xFFE7F0E8)),
        'cancelled' => (const Color(0xFFB42318), const Color(0xFFFDECEA)),
        _ => (const Color(0xFF3E453C), const Color(0xFFEEF0EB)),
      };
}

/// Τα έξτρα ενός μήνα (μήνας = οποιαδήποτε μέρα του).
Future<List<ExtraJob>> loadExtrasOfMonth(DateTime month) async {
  final from = DateTime(month.year, month.month);
  final to = DateTime(month.year, month.month + 1);
  final rows = await db
      .from('extra_jobs')
      .select()
      .gte('scheduled_at', from.toUtc().toIso8601String())
      .lt('scheduled_at', to.toUtc().toIso8601String())
      .order('scheduled_at');
  return rows.map(ExtraJob.fromMap).toList();
}

Future<void> setExtraStatus(ExtraJob e, String status) async {
  await db.from('extra_jobs').update({'status': status}).eq('id', e.id!);
}
