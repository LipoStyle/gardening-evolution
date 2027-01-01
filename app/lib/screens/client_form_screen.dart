import 'package:flutter/material.dart';
// Μόνο το FilteringTextInputFormatter: το services.dart έχει κι αυτό μια
// κλάση TextInput που συγκρούεται με το δικό μας widget.
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../models/client.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart' show isoDate;
import '../widgets/common.dart';
import '../widgets/layout.dart';

/// Νέος πελάτης (client == null) ή επεξεργασία υπάρχοντος.
/// Επιστρέφει true αν αποθηκεύτηκε κάτι.
class ClientFormScreen extends StatefulWidget {
  const ClientFormScreen({super.key, this.client});
  final Client? client;

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.client?.name.trim());
  late final _surname = TextEditingController(text: widget.client?.surname.trim());
  late final _mobile = TextEditingController(text: widget.client?.mobile);
  late final _city = TextEditingController(text: widget.client?.city?.trim());
  late final _subscription = TextEditingController(text: _numText(widget.client?.subscription));
  late final _maxVisits = TextEditingController(text: '${widget.client?.maxVisits ?? 4}');
  late String? _gender = widget.client?.gender?.toLowerCase();
  late final Set<String> _days = {
    for (final d in widget.client?.preferredDays ?? const <String>[])
      dayCodes.firstWhere((c) => c.toLowerCase() == d.toLowerCase(), orElse: () => d),
  };
  late DateTime? _start = widget.client?.startDate;
  bool _saving = false;

  bool get _isNew => widget.client == null;

  static String? _numText(num? n) {
    if (n == null) return null;
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  @override
  void dispose() {
    for (final c in [_name, _surname, _mobile, _city, _subscription, _maxVisits]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);

    final client = Client(
      id: widget.client?.id ?? '',
      name: _name.text.trim(),
      surname: _surname.text.trim(),
      gender: _gender,
      mobile: nullIfEmpty(_mobile.text.replaceAll(' ', '')),
      city: nullIfEmpty(_city.text),
      subscription: num.tryParse(_subscription.text.trim().replaceAll(',', '.')),
      maxVisits: int.tryParse(_maxVisits.text.trim()) ?? 4,
      // Με τη σειρά της εβδομάδας, όχι με τη σειρά που πατήθηκαν.
      preferredDays: [for (final c in dayCodes) if (_days.contains(c)) c],
    );

    final data = {
      ...client.toMap(),
      // Μόνο αν άλλαξε, ώστε η φόρμα να δουλεύει και χωρίς το 010_client_start_date.sql.
      if (_start != widget.client?.startDate) 'start_date': _start == null ? null : isoDate(_start!),
    };

    try {
      if (_isNew) {
        await db.from('clients').insert(data);
      } else {
        await db.from('clients').update(data).eq('id', widget.client!.id);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(
          context,
          '$e'.contains('start_date')
              ? 'Για την έναρξη συνεργασίας τρέξε πρώτα το supabase/010_client_start_date.sql στη Supabase.'
              : e,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέος πελάτης' : 'Επεξεργασία πελάτη')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextInput(label: 'Όνομα', controller: _name, hint: 'π.χ. Πέτρος', required: true),
            TextInput(label: 'Επώνυμο', controller: _surname, hint: 'π.χ. Μπίτσος', required: true),
            DropdownInput<String>(
              label: 'Φύλο',
              value: genders.containsKey(_gender) ? _gender : null,
              items: [(null, '—'), for (final e in genders.entries) (e.key, e.value)],
              onChanged: (v) => setState(() => _gender = v),
            ),
            Labeled(
              'Κινητό',
              child: TextFormField(
                controller: _mobile,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
                decoration: const InputDecoration(hintText: 'π.χ. +306912345678'),
              ),
            ),
            TextInput(label: 'Πόλη / περιοχή', controller: _city, hint: 'π.χ. Χρισσό'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Labeled(
                    'Συνδρομή (€)',
                    child: TextFormField(
                      controller: _subscription,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(hintText: 'π.χ. 325'),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) return null;
                        return num.tryParse(t.replaceAll(',', '.')) == null ? 'Μη έγκυρο ποσό' : null;
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Labeled(
                    'Επισκέψεις / μήνα',
                    child: TextFormField(
                      controller: _maxVisits,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        return (n == null || n < 1) ? 'Από 1 και πάνω' : null;
                      },
                    ),
                  ),
                ),
              ],
            ),
            DateInput(
              label: 'Έναρξη συνεργασίας (κενό = μήνας καταχώρησης)',
              value: _start,
              onChanged: (v) => setState(() => _start = v),
            ),
            Labeled(
              'Προτιμώμενες μέρες (προαιρετικά)',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < dayCodes.length; i++)
                    FilterChip(
                      label: Text(dayLabels[i]),
                      selected: _days.contains(dayCodes[i]),
                      showCheckmark: false,
                      selectedColor: AppColors.green,
                      backgroundColor: AppColors.surface,
                      labelStyle: TextStyle(
                        color: _days.contains(dayCodes[i]) ? Colors.white : const Color(0xFF3E453C),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: _days.contains(dayCodes[i]) ? AppColors.green : AppColors.inputBorder,
                      ),
                      onSelected: (on) => setState(() {
                        if (on) {
                          _days.add(dayCodes[i]);
                        } else {
                          _days.remove(dayCodes[i]);
                        }
                      }),
                    ),
                ],
              ),
            ),
            FormButtons(saving: _saving, onSave: _save),
          ],
        ),
      )),
    );
  }
}
