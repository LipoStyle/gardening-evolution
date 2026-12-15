import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      // Δεν χρειάζεται πλοήγηση: το AuthGate αλλάζει οθόνη μόνο του.
    } on AuthException {
      setState(() => _error = 'Λάθος email ή κωδικός.');
    } catch (_) {
      setState(() => _error = 'Δεν ήταν δυνατή η σύνδεση. Έλεγξε το internet.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Στέλνει email με σύνδεσμο για νέο κωδικό.
  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Γράψε πρώτα το email σου και πάτα ξανά «Ξέχασα τον κωδικό».');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        // Στο web ο σύνδεσμος γυρνάει σε αυτό το site. Η διεύθυνση πρέπει
        // να είναι στο Supabase → Authentication → URL Configuration.
        redirectTo: kIsWeb ? Uri.base.origin : null,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Έλεγξε το email σου'),
          content: Text(
            'Αν το $email είναι ο λογαριασμός σου, θα σου έρθει email με σύνδεσμο. '
            'Άνοιξέ τον από αυτή τη συσκευή για να βάλεις νέο κωδικό.',
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ],
        ),
      );
    } on AuthException catch (e) {
      setState(() => _error = e.statusCode == '429'
          ? 'Έστειλες πολλά email μαζί. Περίμενε λίγο και δοκίμασε ξανά.'
          : 'Δεν στάλθηκε το email: ${e.message}');
    } catch (_) {
      setState(() => _error = 'Δεν στάλθηκε το email. Έλεγξε το internet.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Λογότυπο και τίτλος
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(Icons.eco_outlined, color: Colors.white, size: 36),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Gardening Evolution',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5),
            ),
            const SizedBox(height: 6),
            const Text(
              'Συνδέσου για να συνεχίσεις',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: AppColors.textMuted),
            ),
            const SizedBox(height: 40),

            // Email
            const _FieldLabel('Email'),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(hintText: 'you@example.com'),
              validator: (v) =>
                  (v == null || !v.contains('@')) ? 'Γράψε ένα έγκυρο email' : null,
            ),
            const SizedBox(height: 18),

            // Κωδικός
            const _FieldLabel('Κωδικός'),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _signIn(),
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Εμφάνιση κωδικού' : 'Απόκρυψη κωδικού',
                  icon: Icon(_hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Γράψε τον κωδικό σου' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _loading ? null : _forgotPassword,
                child: const Text('Ξέχασα τον κωδικό'),
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 14)),
            ],
            const SizedBox(height: 26),

            FilledButton(
              onPressed: _loading ? null : _signIn,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Text('Σύνδεση'),
            ),
          ],
        ),
      ),
    );

    final formSide = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: form,
        ),
      ),
    );

    // Σε μεγάλη οθόνη: πράσινο πάνελ με την ταυτότητα αριστερά, φόρμα δεξιά.
    if (!isWideLayout(context)) return Scaffold(body: formSide);
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(child: _BrandPanel()),
          Expanded(child: formSide),
        ],
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    const white70 = Color(0xB3FFFFFF);
    return Container(
      color: AppColors.greenDark,
      padding: const EdgeInsets.all(56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.eco_outlined, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              const Text('Gardening Evolution',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
            ],
          ),
          const Spacer(),
          const Text(
            'Όλη η δουλειά του κήπου,\nσε ένα σημείο.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 38,
              height: 1.15,
              fontWeight: FontWeight.w700,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Πελάτες, ραντεβού, πληρωμές, φάρμακα και εργαλεία, οργανωμένα και πάντα διαθέσιμα.',
            style: TextStyle(color: white70, fontSize: 16, height: 1.5),
          ),
          const SizedBox(height: 36),
          for (final (icon, text) in const [
            (Icons.people_outline, 'Καρτέλα για κάθε πελάτη και ακίνητο'),
            (Icons.calendar_month_outlined, 'Ημερολόγιο με ραντεβού και έξτρα δουλειές'),
            (Icons.science_outlined, 'Αρχείο φαρμάκων, φυτών και εργαλείων'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Icon(icon, color: white70, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15))),
                ],
              ),
            ),
          const Spacer(),
          Text('© ${DateTime.now().year} Gardening Evolution',
              style: const TextStyle(color: white70, fontSize: 13)),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF3E453C)),
      ),
    );
  }
}
