import 'package:supabase_flutter/supabase_flutter.dart';

/// Το όνομα του συνδεδεμένου χρήστη (ή το πρώτο μέρος του email).
String currentUserName() {
  final user = Supabase.instance.client.auth.currentUser;
  final name = user?.userMetadata?['name'] as String?;
  if (name != null && name.isNotEmpty) return name;
  return user?.email?.split('@').first ?? '';
}

String? currentUserEmail() => Supabase.instance.client.auth.currentUser?.email;

/// «Γιώργος Παπαδόπουλος» → «ΓΠ».
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();
}

String greetingNow() => DateTime.now().hour < 12 ? 'Καλημέρα' : 'Καλησπέρα';
