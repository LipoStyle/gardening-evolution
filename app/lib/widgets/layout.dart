import 'package:flutter/material.dart';

/// Από αυτό το πλάτος και πάνω η εφαρμογή δείχνει πλαϊνό μενού
/// (υπολογιστής, μεγάλο tablet). Κάτω από αυτό μένει όπως στο κινητό.
const double kWideBreakpoint = 1000;

/// Μέγιστο πλάτος περιεχομένου σε μεγάλη οθόνη, για να μην «απλώνει».
const double kContentMaxWidth = 1200;

/// Μέγιστο πλάτος φόρμας: οι φόρμες διαβάζονται καλύτερα σε στενή στήλη.
const double kFormMaxWidth = 760;

bool isWideLayout(BuildContext context) => MediaQuery.sizeOf(context).width >= kWideBreakpoint;

/// Περιορίζει το πλάτος μιας φόρμας σε μεγάλες οθόνες.
/// Στο κινητό δεν αλλάζει τίποτα.
class FormWidth extends StatelessWidget {
  const FormWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kFormMaxWidth),
        child: child,
      ),
    );
  }
}

/// Κάρτες σε στήλες: μία στήλη στο κινητό, δύο ή τρεις σε μεγάλη οθόνη.
/// Οι κάρτες της ίδιας σειράς παίρνουν το ίδιο ύψος.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minItemWidth = 340, this.spacing = 12});

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + spacing) / (minItemWidth + spacing)).floor().clamp(1, 4);
        if (columns == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in children)
                Padding(
                  padding: EdgeInsets.only(bottom: spacing - 2),
                  child: c,
                ),
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += columns) {
          rows.add(
            Padding(
              padding: EdgeInsets.only(bottom: spacing),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < columns; j++) ...[
                      if (j > 0) SizedBox(width: spacing),
                      Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }
}
