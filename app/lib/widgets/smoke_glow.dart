import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Απαλός φωτισμός σαν καπνός, γύρω γύρω στο εσωτερικό μιας κάρτας.
/// Ξεθωριάζει προς το κέντρο, ώστε τα γράμματα να μένουν καθαρά.
class SmokeGlow extends StatelessWidget {
  const SmokeGlow({super.key, required this.color, required this.child, this.radius = 18, this.seed = 0});

  /// null = χωρίς φωτισμό (π.χ. όσο φορτώνει).
  final Color? color;
  final double radius;

  /// Διαφορετικό seed = διαφορετικό σχήμα καπνού σε κάθε κάρτα.
  final int seed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = color;
    return CustomPaint(
      painter: c == null ? null : _SmokePainter(c, radius, seed),
      child: child,
    );
  }
}

class _SmokePainter extends CustomPainter {
  const _SmokePainter(this.color, this.radius, this.seed);
  final Color color;
  final double radius;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(edge);

    // Σταθερή λάμψη σε όλο το περίγραμμα.
    canvas.drawRRect(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..color = color.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Τουλούπες καπνού: ακανόνιστες θολές κηλίδες κατά μήκος της άκρης.
    final random = math.Random(seed);
    final puff = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11);
    for (final metric in (Path()..addRRect(edge)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 22 + random.nextDouble() * 26) {
        final at = metric.getTangentForOffset(d)!.position;
        canvas.drawOval(
          Rect.fromCenter(
            center: at,
            width: 30 + random.nextDouble() * 44,
            height: 30 + random.nextDouble() * 44,
          ),
          puff,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SmokePainter old) =>
      old.color != color || old.radius != radius || old.seed != seed;
}
