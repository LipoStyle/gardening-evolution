import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Προσωρινή οθόνη για τις καρτέλες που δεν έχουμε φτιάξει ακόμα.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const Center(
        child: Text(
          'Έρχεται σύντομα',
          style: TextStyle(fontSize: 15, color: AppColors.textMuted),
        ),
      ),
    );
  }
}
