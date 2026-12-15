import 'package:flutter/material.dart';

import '../models/inventory.dart';
import '../widgets/common.dart';
import '../widgets/layout.dart';
import 'entity_list_screen.dart';

Future<List<Tool>> loadTools() async {
  final rows = await db.from('tools').select('*, storages(name)').order('name');
  return rows.map(Tool.fromMap).toList();
}

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EntityListScreen<Tool>(
      title: 'Εργαλεία',
      addTooltip: 'Νέο εργαλείο',
      searchHint: 'Αναζήτηση εργαλείου',
      emptyText: 'Δεν έχεις προσθέσει ακόμα εργαλεία.\nΠάτα το + για να βάλεις το πρώτο.',
      load: loadTools,
      searchText: (t) => '${t.name} ${t.model ?? ''} ${t.storageName ?? ''}',
      filters: [for (final e in toolStatuses.entries) (e.key, e.value)],
      matchesFilter: (t, key) => t.status == key,
      itemBuilder: (context, t, onTap) {
        final (fg, bg) = t.statusColors;
        return ItemCard(
          icon: Icons.handyman_outlined,
          title: t.name,
          subtitle: t.model,
          place: t.storageName ?? 'Χωρίς αποθήκη',
          trailing: Pill(t.statusLabel, fg: fg, bg: bg),
          onTap: onTap,
        );
      },
      openForm: (context, t) => Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => ToolFormScreen(tool: t)),
      ),
    );
  }
}

class ToolFormScreen extends StatefulWidget {
  const ToolFormScreen({super.key, this.tool});
  final Tool? tool;

  @override
  State<ToolFormScreen> createState() => _ToolFormScreenState();
}

class _ToolFormScreenState extends State<ToolFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.tool?.name);
  late final _model = TextEditingController(text: widget.tool?.model);
  late final _notes = TextEditingController(text: widget.tool?.notes);
  late DateTime? _purchase = widget.tool?.purchaseDate;
  late String _status = widget.tool?.status ?? 'ok';
  late String? _storageId = widget.tool?.storageId;
  bool _saving = false;

  bool get _isNew => widget.tool?.id == null;

  @override
  void dispose() {
    _name.dispose();
    _model.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = Tool(
      name: _name.text.trim(),
      model: nullIfEmpty(_model.text),
      purchaseDate: _purchase,
      status: _status,
      storageId: _storageId,
      notes: nullIfEmpty(_notes.text),
    ).toMap();
    try {
      if (_isNew) {
        await db.from('tools').insert(data);
      } else {
        await db.from('tools').update(data).eq('id', widget.tool!.id!);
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
    if (!await confirmDelete(context, 'εργαλείου')) return;
    try {
      await db.from('tools').delete().eq('id', widget.tool!.id!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέο εργαλείο' : 'Εργαλείο')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextInput(label: 'Όνομα', controller: _name, hint: 'π.χ. Αλυσοπρίονο', required: true),
            TextInput(label: 'Μάρκα / μοντέλο', controller: _model, hint: 'π.χ. Stihl MS 251'),
            DropdownInput<String>(
              label: 'Κατάσταση',
              value: _status,
              items: [for (final e in toolStatuses.entries) (e.key, e.value)],
              onChanged: (v) => setState(() => _status = v ?? 'ok'),
            ),
            StorageInput(value: _storageId, onChanged: (v) => setState(() => _storageId = v)),
            DateInput(
              label: 'Ημερομηνία αγοράς',
              value: _purchase,
              onChanged: (v) => setState(() => _purchase = v),
            ),
            TextInput(label: 'Σημειώσεις', controller: _notes, lines: 3),
            FormButtons(saving: _saving, onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      )),
    );
  }
}
