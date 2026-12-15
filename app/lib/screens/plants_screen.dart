import 'package:flutter/material.dart';

import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/layout.dart';
import 'entity_list_screen.dart';

Future<List<Plant>> loadPlants() async {
  final rows = await db.from('plants').select().order('name');
  return rows.map(Plant.fromMap).toList();
}

class PlantsScreen extends StatelessWidget {
  const PlantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EntityListScreen<Plant>(
      title: 'Δέντρα & Φυτά',
      addTooltip: 'Νέο φυτό',
      searchHint: 'Αναζήτηση δέντρου ή φυτού',
      emptyText: 'Δεν έχεις προσθέσει ακόμα δέντρα ή φυτά.\nΠάτα το + για να βάλεις το πρώτο.',
      load: loadPlants,
      searchText: (p) => '${p.name} ${p.scientificName ?? ''} ${p.kind ?? ''}',
      filters: [
        ('_now', 'Κλάδεμα αυτόν τον μήνα'),
        for (final k in plantKinds) (k, k),
      ],
      matchesFilter: (p, key) => key == '_now' ? p.pruneThisMonth : p.kind == key,
      itemBuilder: (context, p, onTap) => ItemCard(
        icon: Icons.park_outlined,
        title: p.name,
        subtitle: nullIfEmpty([p.scientificName, p.kind].whereType<String>().join(' · ')),
        extra: 'Κλάδεμα: ${formatMonths(p.pruneMonths)}',
        trailing: p.pruneThisMonth
            ? const Pill('Αυτόν τον μήνα', fg: Colors.white, bg: AppColors.green)
            : null,
        onTap: onTap,
      ),
      openForm: (context, p) => Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => PlantFormScreen(plant: p)),
      ),
    );
  }
}

class PlantFormScreen extends StatefulWidget {
  const PlantFormScreen({super.key, this.plant});
  final Plant? plant;

  @override
  State<PlantFormScreen> createState() => _PlantFormScreenState();
}

class _PlantFormScreenState extends State<PlantFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plant?.name);
  late final _sci = TextEditingController(text: widget.plant?.scientificName);
  late final _pruning = TextEditingController(text: widget.plant?.pruning);
  late final _watering = TextEditingController(text: widget.plant?.watering);
  late final _fert = TextEditingController(text: widget.plant?.fertilizing);
  late final _diseases = TextEditingController(text: widget.plant?.diseases);
  late final _sun = TextEditingController(text: widget.plant?.sunSoil);
  late final _notes = TextEditingController(text: widget.plant?.notes);
  late String? _kind = widget.plant?.kind;
  late final Set<int> _months = {...?widget.plant?.pruneMonths};
  bool _saving = false;

  bool get _isNew => widget.plant?.id == null;

  @override
  void dispose() {
    for (final c in [_name, _sci, _pruning, _watering, _fert, _diseases, _sun, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = Plant(
      name: _name.text.trim(),
      scientificName: nullIfEmpty(_sci.text),
      kind: _kind,
      pruneMonths: (_months.toList()..sort()),
      pruning: nullIfEmpty(_pruning.text),
      watering: nullIfEmpty(_watering.text),
      fertilizing: nullIfEmpty(_fert.text),
      diseases: nullIfEmpty(_diseases.text),
      sunSoil: nullIfEmpty(_sun.text),
      notes: nullIfEmpty(_notes.text),
    ).toMap();
    try {
      if (_isNew) {
        await db.from('plants').insert(data);
      } else {
        await db.from('plants').update(data).eq('id', widget.plant!.id!);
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
    if (!await confirmDelete(context, 'φυτού')) return;
    try {
      await db.from('plants').delete().eq('id', widget.plant!.id!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kinds = [...plantKinds, if (_kind != null && !plantKinds.contains(_kind)) _kind!];
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέο δέντρο / φυτό' : 'Δέντρο / φυτό')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextInput(label: 'Όνομα', controller: _name, hint: 'π.χ. Λεμονιά', required: true),
            TextInput(label: 'Επιστημονικό όνομα', controller: _sci, hint: 'π.χ. Citrus limon'),
            DropdownInput<String>(
              label: 'Τύπος',
              value: _kind,
              items: [(null, '—'), for (final k in kinds) (k, k)],
              onChanged: (v) => setState(() => _kind = v),
            ),
            Labeled(
              'Μήνες κλαδέματος',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var m = 1; m <= 12; m++)
                    FilterChip(
                      label: Text(monthShort[m - 1]),
                      selected: _months.contains(m),
                      showCheckmark: false,
                      selectedColor: AppColors.green,
                      backgroundColor: AppColors.surface,
                      labelStyle: TextStyle(
                        color: _months.contains(m) ? Colors.white : const Color(0xFF3E453C),
                        fontWeight: FontWeight.w500,
                      ),
                      side: BorderSide(color: _months.contains(m) ? AppColors.green : AppColors.inputBorder),
                      onSelected: (on) => setState(() => on ? _months.add(m) : _months.remove(m)),
                    ),
                ],
              ),
            ),
            TextInput(label: 'Πώς κλαδεύεται', controller: _pruning, lines: 3),
            TextInput(label: 'Πότισμα', controller: _watering, lines: 2),
            TextInput(label: 'Λίπανση', controller: _fert, lines: 2),
            TextInput(label: 'Ασθένειες & εχθροί', controller: _diseases, lines: 3,
                hint: 'Τι το προσβάλλει και με τι το αντιμετωπίζεις'),
            TextInput(label: 'Ήλιος & έδαφος', controller: _sun, lines: 2),
            TextInput(label: 'Σημειώσεις', controller: _notes, lines: 3),
            FormButtons(saving: _saving, onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      )),
    );
  }
}
