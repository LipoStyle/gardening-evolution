import 'package:flutter/material.dart';

import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/layout.dart';
import 'entity_list_screen.dart';

Future<List<Remedy>> loadRemedies() async {
  final rows = await db.from('remedies').select('*, storages(name)').order('name');
  return rows.map(Remedy.fromMap).toList();
}

class RemediesScreen extends StatelessWidget {
  const RemediesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EntityListScreen<Remedy>(
      title: 'Φάρμακα',
      addTooltip: 'Νέο φάρμακο',
      searchHint: 'Αναζήτηση φαρμάκου',
      emptyText: 'Δεν έχεις προσθέσει ακόμα φάρμακα.\nΠάτα το + για να βάλεις το πρώτο.',
      load: loadRemedies,
      searchText: (r) => '${r.name} ${r.activeIngredient ?? ''} ${r.kind ?? ''} ${r.storageName ?? ''}',
      filters: [
        ('_soon', 'Λήγουν σύντομα'),
        for (final k in remedyKinds) (k, k),
      ],
      matchesFilter: (r, key) => key == '_soon' ? (r.expiresSoon || r.isExpired) : r.kind == key,
      itemBuilder: (context, r, onTap) {
        final sub = [r.kind, r.quantity].whereType<String>().join(' · ');
        Widget? trailing;
        if (r.expiryDate != null) {
          final label = formatMonthYearShort(r.expiryDate!);
          trailing = Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(r.isExpired ? 'Έληξε' : 'Λήξη',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              const SizedBox(height: 4),
              if (r.isExpired)
                Pill(label, fg: AppColors.danger, bg: const Color(0xFFFDECEA))
              else if (r.expiresSoon)
                Pill(label, fg: const Color(0xFF92400E), bg: const Color(0xFFFDF0DF))
              else
                Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          );
        }
        return ItemCard(
          icon: Icons.science_outlined,
          title: r.name,
          subtitle: sub.isEmpty ? null : sub,
          place: r.storageName ?? 'Χωρίς αποθήκη',
          trailing: trailing,
          onTap: onTap,
        );
      },
      openForm: (context, r) => Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => RemedyFormScreen(remedy: r)),
      ),
    );
  }
}

class RemedyFormScreen extends StatefulWidget {
  const RemedyFormScreen({super.key, this.remedy});
  final Remedy? remedy;

  @override
  State<RemedyFormScreen> createState() => _RemedyFormScreenState();
}

class _RemedyFormScreenState extends State<RemedyFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.remedy?.name);
  late final _ingredient = TextEditingController(text: widget.remedy?.activeIngredient);
  late final _dosage = TextEditingController(text: widget.remedy?.dosage);
  late final _quantity = TextEditingController(text: widget.remedy?.quantity);
  late final _notes = TextEditingController(text: widget.remedy?.notes);
  late String? _kind = widget.remedy?.kind;
  late DateTime? _expiry = widget.remedy?.expiryDate;
  late String? _storageId = widget.remedy?.storageId;
  bool _saving = false;

  bool get _isNew => widget.remedy?.id == null;

  @override
  void dispose() {
    for (final c in [_name, _ingredient, _dosage, _quantity, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = Remedy(
      name: _name.text.trim(),
      activeIngredient: nullIfEmpty(_ingredient.text),
      kind: _kind,
      dosage: nullIfEmpty(_dosage.text),
      quantity: nullIfEmpty(_quantity.text),
      expiryDate: _expiry,
      storageId: _storageId,
      notes: nullIfEmpty(_notes.text),
    ).toMap();
    try {
      if (_isNew) {
        await db.from('remedies').insert(data);
      } else {
        await db.from('remedies').update(data).eq('id', widget.remedy!.id!);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context, 'φαρμάκου')) return;
    try {
      await db.from('remedies').delete().eq('id', widget.remedy!.id!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Αν ο τύπος στη βάση δεν είναι στη λίστα, τον κρατάμε ως επιλογή.
    final kinds = [...remedyKinds, if (_kind != null && !remedyKinds.contains(_kind)) _kind!];
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέο φάρμακο' : 'Φάρμακο')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextInput(label: 'Όνομα', controller: _name, hint: 'π.χ. Χαλκούχο σκεύασμα', required: true),
            DropdownInput<String>(
              label: 'Τύπος',
              value: _kind,
              items: [(null, '—'), for (final k in kinds) (k, k)],
              onChanged: (v) => setState(() => _kind = v),
            ),
            TextInput(label: 'Δραστική ουσία', controller: _ingredient),
            TextInput(label: 'Δοσολογία', controller: _dosage, hint: 'Όπως γράφει η ετικέτα', lines: 2),
            TextInput(label: 'Ποσότητα που έχεις', controller: _quantity, hint: 'π.χ. 2 lt'),
            DateInput(label: 'Ημερομηνία λήξης', value: _expiry, onChanged: (v) => setState(() => _expiry = v)),
            StorageInput(value: _storageId, onChanged: (v) => setState(() => _storageId = v)),
            TextInput(label: 'Σημειώσεις', controller: _notes, lines: 3),
            FormButtons(saving: _saving, onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      )),
    );
  }
}
