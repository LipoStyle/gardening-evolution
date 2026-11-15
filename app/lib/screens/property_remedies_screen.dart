import 'package:flutter/material.dart';

import '../models/client.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'remedies_screen.dart' show RemedyFormScreen, loadRemedies;

/// Κατάσταση φαρμάκου στο σπίτι. Οι τιμές είναι αυτές που γράφει το site.
/// Αν το site χρησιμοποιεί άλλες, αλλάζεις μόνο αυτόν τον πίνακα.
const propertyRemedyStatuses = <String, String>{
  'owned': 'Υπάρχει στο σπίτι',
  'needed': 'Χρειάζεται',
};

String _statusLabel(String? s) => propertyRemedyStatuses[s] ?? (s ?? '—');

/// Φάρμακα ενός σπιτιού (πίνακας client_remedies). Επιστρέφει true αν άλλαξε κάτι.
class PropertyRemediesScreen extends StatefulWidget {
  const PropertyRemediesScreen({super.key, required this.client});
  final Client client;

  @override
  State<PropertyRemediesScreen> createState() => _PropertyRemediesScreenState();
}

class _PropertyRemediesScreenState extends State<PropertyRemediesScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  bool _changed = false;
  bool _saving = false;

  // Φόρμα προσθήκης
  Remedy? _picked;
  final _qty = TextEditingController();
  String _status = 'owned';

  Future<List<Map<String, dynamic>>> _load() => db
      .from('client_remedies')
      .select('*, remedies(name, kind)')
      .eq('client_id', widget.client.id)
      .order('created_at');

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    await f;
  }

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final r = await showModalBottomSheet<Remedy>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _RemedyPicker(),
    );
    if (r != null) {
      setState(() {
        _picked = r;
      });
    }
  }

  Future<void> _add() async {
    final r = _picked;
    if (r == null) {
      showError(context, 'Διάλεξε πρώτα φάρμακο');
      return;
    }
    setState(() {
      _saving = true;
    });
    try {
      await db.from('client_remedies').insert({
        'client_id': widget.client.id,
        'remedy_id': r.id,
        'name': r.name, // το site διαβάζει το όνομα από εδώ
        'quantity': nullIfEmpty(_qty.text),
        'status': _status,
      });
      _changed = true;
      setState(() {
        _picked = null;
        _qty.clear();
        _status = 'owned';
      });
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _edit(Map<String, dynamic> row) async {
    final result = await showDialog<(String?, String)>(
      context: context,
      builder: (_) => _EditDialog(
        name: _nameOf(row),
        quantity: row['quantity']?.toString(),
        status: (row['status'] ?? 'owned').toString(),
      ),
    );
    if (result == null) return;
    final (qty, status) = result;
    try {
      await db
          .from('client_remedies')
          .update({'quantity': nullIfEmpty(qty ?? ''), 'status': status})
          .eq('id', row['id'] as String);
      _changed = true;
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    if (!await confirmDelete(context, '«${_nameOf(row)}» από αυτό το σπίτι')) return;
    try {
      await db.from('client_remedies').delete().eq('id', row['id'] as String);
      _changed = true;
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  static String _nameOf(Map<String, dynamic> row) {
    final linked = row['remedies'];
    final n = linked is Map ? linked['name'] : null;
    return (n ?? row['name'] ?? '').toString();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Φάρμακα σπιτιού')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.client.fullName, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
            const SizedBox(height: 12),
            _addCard(),
            const SizedBox(height: 20),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done && !snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);
                final rows = snap.data!;
                if (rows.isEmpty) return const EmptyState('Δεν υπάρχουν φάρμακα για αυτό το σπίτι');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RowCard(
                          name: _nameOf(r),
                          kind: (r['remedies'] is Map) ? (r['remedies']['kind'] as String?) : null,
                          quantity: r['quantity']?.toString(),
                          status: r['status']?.toString(),
                          onEdit: () => _edit(r),
                          onDelete: () => _delete(r),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _addCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Καταγραφή φαρμάκου', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Labeled(
            'Φάρμακο *',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pick,
              child: InputDecorator(
                decoration: const InputDecoration(suffixIcon: Icon(Icons.search)),
                child: Text(
                  _picked?.name ?? 'Αναζήτηση στο αρχείο φαρμάκων',
                  style: TextStyle(
                    fontSize: 16,
                    color: _picked == null ? AppColors.textMuted : AppColors.text,
                  ),
                ),
              ),
            ),
          ),
          Labeled(
            'Ποσότητα σε αυτό το σπίτι',
            child: TextField(
              controller: _qty,
              decoration: const InputDecoration(hintText: 'π.χ. 2 lt, μισό μπουκάλι'),
            ),
          ),
          Labeled(
            'Κατάσταση',
            child: SegmentedButton<String>(
              segments: [
                for (final e in propertyRemedyStatuses.entries)
                  ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {_status},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() {
                _status = s.first;
              }),
            ),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _add,
            icon: const Icon(Icons.add),
            label: const Text('Προσθήκη'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ],
      ),
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.name,
    required this.kind,
    required this.quantity,
    required this.status,
    required this.onEdit,
    required this.onDelete,
  });

  final String name;
  final String? kind;
  final String? quantity;
  final String? status;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final needed = status == 'needed';
    final sub = [kind, quantity == null || quantity!.isEmpty ? null : 'Ποσότητα: $quantity']
        .whereType<String>()
        .join(' · ');
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              const Icon(Icons.science_outlined, color: AppColors.textMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(sub, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    ],
                    const SizedBox(height: 6),
                    needed
                        ? Pill(_statusLabel(status), fg: const Color(0xFF92400E), bg: const Color(0xFFFDF0DF))
                        : Pill(_statusLabel(status)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Επιλογές',
                onSelected: (v) {
                  if (v == 'edit') {
                    onEdit();
                  } else {
                    onDelete();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Ποσότητα / κατάσταση')),
                  PopupMenuItem(value: 'delete', child: Text('Αφαίρεση από το σπίτι')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Αλλαγή ποσότητας και κατάστασης. Επιστρέφει (ποσότητα, κατάσταση).
class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.name, required this.quantity, required this.status});
  final String name;
  final String? quantity;
  final String status;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _qty = TextEditingController(text: widget.quantity);
  late String _status = widget.status;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = {...propertyRemedyStatuses, if (!propertyRemedyStatuses.containsKey(_status)) _status: _status};
    return AlertDialog(
      title: Text(widget.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _qty,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Ποσότητα'),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: [for (final e in options.entries) ButtonSegment(value: e.key, label: Text(e.value))],
            selected: {_status},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() {
              _status = s.first;
            }),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Άκυρο')),
        TextButton(
          onPressed: () => Navigator.pop<(String?, String)>(context, (_qty.text, _status)),
          child: const Text('Αποθήκευση'),
        ),
      ],
    );
  }
}

/// Αναζήτηση στο κεντρικό αρχείο φαρμάκων. Αν δεν υπάρχει, το δημιουργείς.
class _RemedyPicker extends StatefulWidget {
  const _RemedyPicker();

  @override
  State<_RemedyPicker> createState() => _RemedyPickerState();
}

class _RemedyPickerState extends State<_RemedyPicker> {
  late Future<List<Remedy>> _future = loadRemedies();
  String _query = '';

  Future<void> _createNew() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const RemedyFormScreen()),
    );
    if (created != true || !mounted) return;
    // Διαλέγουμε αυτόματα το φάρμακο που μόλις δημιουργήθηκε.
    final rows = await db
        .from('remedies')
        .select('*, storages(name)')
        .order('created_at', ascending: false)
        .limit(1);
    if (!mounted) return;
    if (rows.isNotEmpty) {
      Navigator.pop(context, Remedy.fromMap(rows.first));
    } else {
      setState(() {
        _future = loadRemedies();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SearchField(
                hint: 'Αναζήτηση φαρμάκου',
                onChanged: (v) => setState(() {
                  _query = v;
                }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: _createNew,
                icon: const Icon(Icons.add),
                label: const Text('Νέο φάρμακο στο αρχείο'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<Remedy>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return ErrorView(
                      error: snap.error,
                      onRetry: () => setState(() {
                        _future = loadRemedies();
                      }),
                    );
                  }
                  final q = normalizeGreek(_query);
                  final list = snap.data!
                      .where((r) => q.isEmpty || normalizeGreek('${r.name} ${r.activeIngredient ?? ''}').contains(q))
                      .toList();
                  if (list.isEmpty) {
                    return const EmptyState(
                        'Δεν βρέθηκε στο αρχείο.\nΠάτα «Νέο φάρμακο στο αρχείο» για να το δημιουργήσεις.');
                  }
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, i) {
                      final r = list[i];
                      return ListTile(
                        leading: const Icon(Icons.science_outlined),
                        title: Text(r.name),
                        subtitle: r.kind == null ? null : Text(r.kind!),
                        onTap: () => Navigator.pop(context, r),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
