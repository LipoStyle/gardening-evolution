import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

SupabaseClient get db => Supabase.instance.client;

/// Το πράσινο κουμπί «+» δεξιά στη μπάρα.
class AddAction extends StatelessWidget {
  const AddAction({super.key, required this.tooltip, required this.onPressed});
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: IconButton.filled(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          fixedSize: const Size(44, 44),
        ),
        icon: const Icon(Icons.add),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search)),
    );
  }
}

/// Οριζόντια σειρά από φίλτρα. options: (κλειδί, ετικέτα). Κλειδί null = «Όλα».
class FilterRow extends StatelessWidget {
  const FilterRow({super.key, required this.options, required this.selected, required this.onSelected});
  final List<(String?, String)> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final (key, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: selected == key,
                onSelected: (_) => onSelected(key),
                showCheckmark: false,
                selectedColor: AppColors.green,
                backgroundColor: AppColors.surface,
                labelStyle: TextStyle(
                  color: selected == key ? Colors.white : const Color(0xFF3E453C),
                  fontWeight: FontWeight.w500,
                ),
                side: BorderSide(color: selected == key ? AppColors.green : AppColors.inputBorder),
                shape: const StadiumBorder(),
              ),
            ),
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.fg = AppColors.green, this.bg = AppColors.greenSoft});
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// Η κάρτα-γραμμή που χρησιμοποιούν Εργαλεία, Φάρμακα και Φυτά.
class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.place,
    this.extra,
    this.trailing,
    this.leading,
    required this.onTap,
  });

  final IconData icon;

  /// Αν δοθεί, μπαίνει στη θέση του εικονιδίου (π.χ. φωτογραφία φυτού).
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? place;
  final String? extra;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading ??
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2EC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: AppColors.textMuted),
                  ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    ],
                    if (extra != null) ...[
                      const SizedBox(height: 3),
                      Text(extra!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Color(0xFF3E453C))),
                    ],
                    if (place != null) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.place_outlined, size: 14, color: Color(0xFF3E453C)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(place!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF3E453C))),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFCBD1C7)),
        ),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final msg = error.toString();
    final missingTable = msg.contains('PGRST205') || msg.contains('does not exist') || msg.contains('Could not find the table');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              missingTable ? 'Ο πίνακας δεν υπάρχει ακόμα στη βάση' : 'Δεν ήταν δυνατή η φόρτωση',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              missingTable ? 'Τρέξε το αρχείο supabase/001_new_tables.sql στο SQL Editor της Supabase.' : msg,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Δοκίμασε ξανά')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Φόρμες

/// Πεδίο με ετικέτα από πάνω, όπως στο design.
class Labeled extends StatelessWidget {
  const Labeled(this.label, {super.key, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF3E453C))),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// Πεδίο κειμένου με ετικέτα. Για πολλές γραμμές δώσε lines > 1.
class TextInput extends StatelessWidget {
  const TextInput({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.lines = 1,
    this.required = false,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final int lines;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Labeled(
      required ? '$label *' : label,
      child: TextFormField(
        controller: controller,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 4,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Υποχρεωτικό πεδίο' : null : null,
      ),
    );
  }
}

/// Επιλογή ημερομηνίας με ετικέτα.
class DateInput extends StatelessWidget {
  const DateInput({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Labeled(
      label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? now,
            firstDate: DateTime(now.year - 30),
            lastDate: DateTime(now.year + 15),
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: value == null
                ? const Icon(Icons.calendar_today_outlined, size: 20)
                : IconButton(
                    tooltip: 'Καθαρισμός',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => onChanged(null),
                  ),
          ),
          child: Text(
            value == null ? 'Επίλεξε ημερομηνία' : formatDate(value!),
            style: TextStyle(fontSize: 16, color: value == null ? AppColors.textMuted : AppColors.text),
          ),
        ),
      ),
    );
  }
}

/// Λίστα επιλογής από σταθερές τιμές (π.χ. τύπος φαρμάκου).
class DropdownInput<T> extends StatelessWidget {
  const DropdownInput({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final List<(T?, String)> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Labeled(
      label,
      child: DropdownButtonFormField<T?>(
        // Το key αναγκάζει το πεδίο να ξαναστηθεί όταν αλλάζει η τιμή ή οι επιλογές.
        key: ValueKey('$label|$value|${items.length}'),
        initialValue: value,
        isExpanded: true,
        items: [
          for (final (v, label) in items) DropdownMenuItem<T?>(value: v, child: Text(label)),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

/// Επιλογή αποθήκης. Φορτώνει μόνη της τις αποθήκες.
class StorageInput extends StatefulWidget {
  const StorageInput({super.key, required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  State<StorageInput> createState() => _StorageInputState();
}

class _StorageInputState extends State<StorageInput> {
  late final Future<List<Storage>> _future =
      db.from('storages').select().order('name').then((r) => r.map(Storage.fromMap).toList());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Storage>>(
      future: _future,
      builder: (context, snap) {
        final list = snap.data ?? const <Storage>[];
        final known = list.any((s) => s.id == widget.value);
        return DropdownInput<String>(
          label: 'Αποθήκη',
          value: known ? widget.value : null,
          items: [
            (null, list.isEmpty ? 'Καμία (φτιάξε αποθήκες στις Αποθήκες)' : 'Καμία'),
            for (final s in list) (s.id, s.name),
          ],
          onChanged: widget.onChanged,
        );
      },
    );
  }
}

// ---------------------------------------------------------------- Διάλογοι

Future<bool> confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Διαγραφή $what;'),
      content: const Text('Η διαγραφή δεν αναιρείται.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Άκυρο')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Διαγραφή'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Σφάλμα: $e')));
}

/// Κάτω μέρος κάθε φόρμας: Αποθήκευση και (σε επεξεργασία) Διαγραφή.
class FormButtons extends StatelessWidget {
  const FormButtons({super.key, required this.saving, required this.onSave, this.onDelete});
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        FilledButton(
          onPressed: saving ? null : onSave,
          child: saving
              ? const SizedBox(
                  width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : const Text('Αποθήκευση'),
        ),
        if (onDelete != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: saving ? null : onDelete,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: Color(0xFFF1C9C9)),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: const Text('Διαγραφή'),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

String? nullIfEmpty(String s) => s.trim().isEmpty ? null : s.trim();

/// Διάλογος με ένα πεδίο κειμένου. Επιστρέφει το κείμενο ή null (Άκυρο).
/// Ο controller ανήκει στον ίδιο τον διάλογο και καθαρίζεται μόνο όταν αυτός
/// κλείσει τελείως, ώστε να μη «σπάει» η εφαρμογή στο Άκυρο.
Future<String?> showTextDialog(
  BuildContext context, {
  required String title,
  String? initial,
  String? hint,
  bool multiline = false,
  TextInputType? keyboardType,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextDialog(title: title, initial: initial, hint: hint, multiline: multiline, keyboardType: keyboardType),
  );
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, this.initial, this.hint, required this.multiline, this.keyboardType});
  final String title;
  final String? initial;
  final String? hint;
  final bool multiline;
  final TextInputType? keyboardType;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        minLines: widget.multiline ? 2 : 1,
        maxLines: widget.multiline ? 6 : 1,
        keyboardType: widget.keyboardType,
        // Στους συνδέσμους όχι κεφαλαίο στην αρχή («Https://»).
        textCapitalization: widget.keyboardType == TextInputType.url
            ? TextCapitalization.none
            : TextCapitalization.sentences,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: widget.multiline ? null : (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Άκυρο')),
        TextButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text('Αποθήκευση')),
      ],
    );
  }
}
