import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

// Σύνδεση με τη Supabase. Το publishable key είναι φτιαγμένο για να είναι
// δημόσιο, άρα επιτρέπεται να υπάρχει μέσα στην εφαρμογή. Η ασφάλεια των
// δεδομένων έρχεται από το RLS, όχι από το να κρύβεται αυτό το κλειδί.
// ΠΟΤΕ μη βάλεις εδώ το service_role / secret key.
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://ccvedybchpsuximxvrcz.supabase.co',
);
const supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_bFFBAbR7fJni96tg-epBaQ_5q6zdtRd',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  runApp(const GardeningApp());
}

class GardeningApp extends StatelessWidget {
  const GardeningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gardening Evolution',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // Σε μεγάλες οθόνες (υπολογιστής, tablet) η εφαρμογή μένει σε μια
      // κεντραρισμένη στήλη, ώστε να φαίνεται ακριβώς όπως στο κινητό.
      // Στο κινητό δεν αλλάζει τίποτα.
      builder: (context, child) {
        final width = MediaQuery.sizeOf(context).width;
        return ColoredBox(
          color: const Color(0xFFE9ECE6),
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width > 560 ? 560 : width,
              height: double.infinity,
              child: child,
            ),
          ),
        );
      },
      home: const AuthGate(),
    );
  }
}

/// Δείχνει Login ή Αρχική ανάλογα με το αν υπάρχει συνδεδεμένος χρήστης.
/// Ακούει τις αλλαγές, οπότε μετά το login/logout αλλάζει οθόνη μόνο του.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        return auth.currentSession == null
            ? const LoginScreen()
            : const HomeScreen();
      },
    );
  }
}
