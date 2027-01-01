import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/format.dart';
import 'inventory.dart';

/// Τι μπορεί να είναι ένα τετραγωνάκι του χάρτη. Κάθε είδος έχει ένα γράμμα
/// (έτσι αποθηκεύεται στη βάση), όνομα και χρώμα «χαρτογραφικού» στυλ.
class Ground {
  const Ground(this.code, this.label, this.color, this.icon);
  final String code;
  final String label;
  final Color color;
  final IconData icon;
}

const groundEmpty = Ground('.', 'Χώμα / κενό', Color(0xFFF3EFE4), Icons.crop_square);

/// Τετραγωνάκια έξω από τα όρια του κτήματος: έτσι ο κάνναβος παίρνει
/// το πραγματικό, ακανόνιστο σχήμα του οικοπέδου.
const groundOutside = Ground('x', 'Εκτός οικοπέδου', Color(0xFFE4E6E1), Icons.block);

const grounds = <Ground>[
  Ground('b', 'Παρτέρι', Color(0xFF9C7A54), Icons.grass),
  Ground('g', 'Γκαζόν', Color(0xFFA9D18E), Icons.yard_outlined),
  Ground('p', 'Διάδρομος', Color(0xFFE3D3AE), Icons.directions_walk),
  Ground('c', 'Μπετό', Color(0xFFC4C6C4), Icons.square_outlined),
  Ground('h', 'Σπίτι', Color(0xFFC99A82), Icons.home_outlined),
  Ground('w', 'Πισίνα / νερό', Color(0xFF8CCBEA), Icons.pool_outlined),
  Ground('r', 'Δρόμος', Color(0xFF8E8F93), Icons.add_road),
  groundEmpty,
  groundOutside,
];

Ground groundOf(String code) =>
    grounds.firstWhere((g) => g.code == code, orElse: () => groundEmpty);

class GardenMap {
  GardenMap({
    required this.id,
    required this.clientId,
    required this.cols,
    required this.rows,
    required this.cellSizeM,
    required String cells,
  }) : cells = _fit(cells, cols * rows);

  final String id;
  final String clientId;
  final int cols;
  final int rows;
  final double cellSizeM;

  /// Ένα γράμμα ανά τετραγωνάκι, σειρά-σειρά από πάνω αριστερά.
  String cells;

  static String _fit(String s, int n) =>
      s.length >= n ? s.substring(0, n) : s + groundEmpty.code * (n - s.length);

  factory GardenMap.fromMap(Map<String, dynamic> m) => GardenMap(
        id: m['id'] as String,
        clientId: m['client_id'] as String,
        cols: (m['cols'] as num).toInt(),
        rows: (m['rows'] as num).toInt(),
        cellSizeM: (m['cell_size_m'] as num?)?.toDouble() ?? 1,
        cells: (m['cells'] ?? '') as String,
      );

  String groundAt(int x, int y) => cells[y * cols + x];

  /// Βάζει ένα είδος εδάφους σε ένα τετραγωνάκι. true αν άλλαξε κάτι.
  bool setGround(int x, int y, String code) {
    final i = y * cols + x;
    if (cells[i] == code) return false;
    cells = cells.replaceRange(i, i + 1, code);
    return true;
  }

  /// Τα κελιά για νέο μέγεθος, κρατώντας ό,τι χωράει από τα παλιά.
  String resized(int newCols, int newRows) {
    final buf = StringBuffer();
    for (var y = 0; y < newRows; y++) {
      for (var x = 0; x < newCols; x++) {
        buf.write(x < cols && y < rows ? groundAt(x, y) : groundEmpty.code);
      }
    }
    return buf.toString();
  }

  /// Πόσα τετραγωνάκια είναι μέσα στο οικόπεδο.
  int get insideCells => cells.split('').where((c) => c != groundOutside.code).length;

  String get areaLabel {
    final w = cols * cellSizeM, h = rows * cellSizeM;
    final area = insideCells * cellSizeM * cellSizeM;
    return '${_m(w)} × ${_m(h)} μ. · οικόπεδο ${_m(area)} τ.μ.';
  }
}

String _m(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// Ένα φυτό πάνω στον χάρτη.
class MapPlant {
  MapPlant({
    required this.id,
    required this.x,
    required this.y,
    this.w = 1,
    this.h = 1,
    this.plant,
    this.label,
    this.notes,
    this.tasks = const [],
  });

  final String id;
  int x, y, w, h;
  Plant? plant;
  final String? label;
  final String? notes;
  List<PlantTask> tasks;

  String get name => label ?? plant?.name ?? 'Φυτό';
  int get pendingCount => tasks.where((t) => !t.done).length;

  bool covers(int cx, int cy) => cx >= x && cx < x + w && cy >= y && cy < y + h;

  /// Θέση και μέγεθος (x, y, w, h) ώστε το φυτό να χωράει σε χάρτη cols × rows.
  (int, int, int, int) fittedTo(int cols, int rows) {
    final nw = math.min(w, cols), nh = math.min(h, rows);
    return (math.min(x, cols - nw), math.min(y, rows - nh), nw, nh);
  }

  /// Φορτώνεται με select('*, plants(*), garden_plant_tasks(*)')
  factory MapPlant.fromMap(Map<String, dynamic> m) {
    final p = m['plants'];
    final t = (m['garden_plant_tasks'] as List?) ?? const [];
    final label = (m['label'] as String?)?.trim();
    final notes = (m['notes'] as String?)?.trim();
    return MapPlant(
      id: m['id'] as String,
      x: (m['x'] as num).toInt(),
      y: (m['y'] as num).toInt(),
      w: (m['w'] as num?)?.toInt() ?? 1,
      h: (m['h'] as num?)?.toInt() ?? 1,
      plant: p is Map<String, dynamic> ? Plant.fromMap(p) : null,
      label: (label == null || label.isEmpty) ? null : label,
      notes: (notes == null || notes.isEmpty) ? null : notes,
      tasks: sortTasks(t.map((e) => PlantTask.fromMap(e as Map<String, dynamic>)).toList()),
    );
  }
}

/// Εκκρεμείς πρώτα (όσες έχουν προθεσμία, με τη σειρά), μετά όσες έγιναν (νεότερη πρώτη).
List<PlantTask> sortTasks(List<PlantTask> tasks) {
  int cmp(PlantTask a, PlantTask b) {
    if (a.done != b.done) return a.done ? 1 : -1;
    if (!a.done) {
      final ad = a.dueOn, bd = b.dueOn;
      if (ad != null && bd != null) return ad.compareTo(bd);
      if (ad != null) return -1;
      if (bd != null) return 1;
      return a.createdAt.compareTo(b.createdAt);
    }
    return (b.doneOn ?? b.createdAt).compareTo(a.doneOn ?? a.createdAt);
  }

  return tasks..sort(cmp);
}

class PlantTask {
  PlantTask({
    required this.id,
    required this.text,
    required this.done,
    required this.createdAt,
    this.doneOn,
    this.dueOn,
  });

  final String id;
  final String text;
  final bool done;
  final DateTime createdAt;
  final DateTime? doneOn;
  final DateTime? dueOn;

  bool get overdue {
    if (done || dueOn == null) return false;
    final now = DateTime.now();
    return dueOn!.isBefore(DateTime(now.year, now.month, now.day));
  }

  factory PlantTask.fromMap(Map<String, dynamic> m) => PlantTask(
        id: m['id'] as String,
        text: (m['text'] ?? '') as String,
        done: m['done'] == true,
        createdAt: DateTime.tryParse('${m['created_at']}') ?? DateTime(2000),
        doneOn: parseDate(m['done_on']),
        dueOn: parseDate(m['due_on']),
      );
}
