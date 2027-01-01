import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/app_shell.dart';
import 'screens/login_screen.dart';
import 'screens/password_screen.dart';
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
      // Ελληνικά στα έτοιμα παράθυρα του Flutter (ημερομηνία, ώρα, κουμπιά).
      locale: const Locale('el'),
      supportedLocales: const [Locale('el')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Η εφαρμογή δείχνει παντού 24ωρη ώρα, άρα και η επιλογή ώρας.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
      home: const AuthGate(),
    );
  }
}

/// Δείχνει Login ή Αρχική ανάλογα με το αν υπάρχει συνδεδεμένος χρήστης.
/// Ακούει τις αλλαγές, οπότε μετά το login/logout αλλάζει οθόνη μόνο του.
/// Αν μπήκες από τον σύνδεσμο «Ξέχασα τον κωδικό», δείχνει πρώτα
/// την οθόνη για νέο κωδικό.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = Supabase.instance.client.auth;
  late final StreamSubscription<AuthState> _sub;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    _sub = _auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() {
        if (state.event == AuthChangeEvent.passwordRecovery) _recovering = true;
        if (state.event == AuthChangeEvent.signedOut) _recovering = false;
      });
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_auth.currentSession == null) return const LoginScreen();
    if (_recovering) {
      return SetPasswordScreen(
        fromRecovery: true,
        onDone: () => setState(() => _recovering = false),
      );
    }
    return const AppShell();
  }
}
