import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

/// Οθόνη για νέο κωδικό. Ανοίγει:
///  - μόνη της, όταν μπαίνεις από τον σύνδεσμο «Ξέχασα τον κωδικό» του email,
///  - από το κουμπί με το κλειδί, όταν θέλεις απλώς να αλλάξεις κωδικό.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key, this.fromRecovery = false, this.onDone});

  /// true όταν ήρθες από το email ανάκτησης.
  final bool fromRecovery;

  /// Τι γίνεται μετά την επιτυχία. Αν λείπει, κλείνει η οθόνη.
  final VoidCallback? onDone;

  static void open(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetPasswordScreen()));
  }

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _hide = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: _password.text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ο νέος κωδικός αποθηκεύτηκε.')),
      );
      if (widget.onDone != null) {
        widget.onDone!();
      } else {
        Navigator.of(context).pop();
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message.toLowerCase().contains('different')
          ? 'Ο νέος κωδικός πρέπει να είναι διαφορετικός από τον παλιό.'
          : 'Δεν αποθηκεύτηκε: ${e.message}');
    } catch (_) {
      setState(() => _error = 'Δεν αποθηκεύτηκε. Έλεγξε το internet.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Νέος κωδικός'),
        automaticallyImplyLeading: !widget.fromRecovery,
        actions: [
          if (widget.fromRecovery)
            TextButton(
              onPressed: () => widget.onDone?.call(),
              child: const Text('Αργότερα'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.fromRecovery
                          ? 'Γράψε τον νέο σου κωδικό${email != null ? ' για το $email' : ''}.'
                          : 'Γράψε τον νέο κωδικό που θέλεις να έχεις.',
                      style: const TextStyle(fontSize: 15, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _password,
                      obscureText: _hide,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: 'Νέος κωδικός',
                        suffixIcon: IconButton(
                          tooltip: _hide ? 'Εμφάνιση κωδικού' : 'Απόκρυψη κωδικού',
                          icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.length < 8) ? 'Τουλάχιστον 8 χαρακτήρες' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _repeat,
                      obscureText: _hide,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(labelText: 'Ξανά ο νέος κωδικός'),
                      onFieldSubmitted: (_) => _save(),
                      validator: (v) => v != _password.text ? 'Οι δύο κωδικοί δεν είναι ίδιοι' : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 14)),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                            )
                          : const Text('Αποθήκευση κωδικού'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
