import 'package:flutter/material.dart';

import '../models/client.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Κοινή οθόνη «τι έχει αυτό το σπίτι» για Εργαλεία και Δέντρα & Φυτά:
/// επιλογή από το κεντρικό αρχείο (ή δημιουργία εκεί), ποσότητα,
/// σημειώσεις και, όπου έχει νόημα, κατάσταση (Υπάρχει / Χρειάζεται).
/// Επιστρέφει true αν άλλαξε κάτι.
class PropertyItemsScreen<T> extends StatefulWidget {
  const PropertyItemsScreen({
    super.key,
    required this.client,
    required this.title,
    required this.addTitle,
    required this.itemLabel,
    required this.table,
    required this.catalogTable,
    required this.fkColumn,
    required this.icon,
    required this.loadCatalog,
    required this.fromCatalogMap,
    required this.idOf,
    required this.nameOf,
    required this.subtitleOf,
    required this.newItemForm,
    required this.newItemLabel,
    this.statuses,
    this.quantityHint = 'π.χ. 2',
    this.notesHint = 'Προαιρετικά',
    this.badgeOf,
    this.leadingOf,
  });

  final Client client;
  final String title; // π.χ. "Εργαλεία σπιτιού"
  final String addTitle; // π.χ. "Καταγραφή εργαλείου"
  final String itemLabel; // π.χ. "Εργαλείο"
  final String table; // π.χ. "client_tools"
  final String catalogTable; // π.χ. "tools"
  final String fkColumn; // π.χ. "tool_id"
  final IconData icon;

  /// Αν επιστρέψει κάτι, μπαίνει στη θέση του εικονιδίου (π.χ. φωτογραφία).
  final Widget? Function(T)? leadingOf;
  final Future<List<T>> Function() loadCatalog;
  final T Function(Map<String, dynamic>) fromCatalogMap;
  final String? Function(T) idOf;
  final String Function(T) nameOf;
  final String? Function(T) subtitleOf;
  final Widget Function() newItemForm;
  final String newItemLabel; // π.χ. "Νέο εργαλείο στο αρχείο"
  final Map<String, String>? statuses; // null = χωρίς κατάσταση
  final String quantityHint;
  final String notesHint;

  /// Προαιρετικό σήμα δίπλα στο όνομα, π.χ. «Κλάδεμα αυτόν τον μήνα».
  final String? Function(T)? badgeOf;

  @override
  State<PropertyItemsScreen<T>> createState() => _PropertyItemsScreenState<T>();
}

class _PropertyItemsScreenState<T> extends State<PropertyItemsScreen<T>> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  bool _changed = false;
  bool _saving = false;

  T? _picked;
  final _qty = TextEditingController();
  final _notes = TextEditingController();
  late String? _status = widget.statuses?.keys.first;

  Future<List<Map<String, dynamic>>> _load() => db
      .from(widget.table)
      .select('*, ${widget.catalogTable}(*)')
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
    _notes.dispose();
    super.dispose();
  }

  T? _itemOf(Map<String, dynamic> row) {
    final m = row[widget.catalogTable];
    return m is Map<String, dynamic> ? widget.fromCatalogMap(m) : null;
  }

  Future<void> _pick() async {
    final r = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CatalogPicker<T>(screen: widget),
    );
    if (r != null) {
      setState(() {
        _picked = r;
      });
    }
  }

  Future<void> _add() async {
    final item = _picked;
    if (item == null) {
      showError(context, 'Διάλεξε πρώτα ${widget.itemLabel.toLowerCase()}');
      return;
    }
    setState(() {
      _saving = true;
    });
    try {
      await db.from(widget.table).insert({
        'client_id': widget.client.id,
        widget.fkColumn: widget.idOf(item),
        'quantity': nullIfEmpty(_qty.text),
        'notes': nullIfEmpty(_notes.text),
        if (widget.statuses != null) 'status': _status,
      });
      _changed = true;
      setState(() {
        _picked = null;
        _qty.clear();
        _notes.clear();
        _status = widget.statuses?.keys.first;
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

  Future<void> _edit(Map<String, dynamic> row, String name) async {
    final result = await showDialog<_EditResult>(
      context: context,
      builder: (_) => _EditDialog(
        title: name,
        quantity: row['quantity']?.toString(),
        notes: row['notes']?.toString(),
        status: row['status']?.toString(),
        statuses: widget.statuses,
        quantityHint: widget.quantityHint,
      ),
    );
    if (result == null) return;
    try {
      await db.from(widget.table).update({
        'quantity': nullIfEmpty(result.quantity),
        'notes': nullIfEmpty(result.notes),
        if (widget.statuses != null) 'status': result.status,
      }).eq('id', row['id'] as String);
      _changed = true;
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete(Map<String, dynamic> row, String name) async {
    if (!await confirmDelete(context, '«$name» από αυτό το σπίτι')) return;
    try {
      await db.from(widget.table).delete().eq('id', row['id'] as String);
      _changed = true;
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(w.title)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(w.client.fullName, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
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
                if (rows.isEmpty) return const EmptyState('Δεν υπάρχει τίποτα καταχωρημένο σε αυτό το σπίτι');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in rows) _rowCard(r),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _rowCard(Map<String, dynamic> r) {
    final w = widget;
    final item = _itemOf(r);
    final name = item == null ? '(διαγραμμένο από το αρχείο)' : w.nameOf(item);
    final qty = r['quantity']?.toString();
    final notes = r['notes']?.toString();
    final status = r['status']?.toString();
    final badge = (item != null && w.badgeOf != null) ? w.badgeOf!(item) : null;
    final details = [
      if (item != null) w.subtitleOf(item),
      if (qty != null && qty.isNotEmpty) 'Ποσότητα: $qty',
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _edit(r, name),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                (item != null ? w.leadingOf?.call(item) : null) ??
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(w.icon, color: AppColors.textMuted),
                    ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(details, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                      ],
                      if (notes != null && notes.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(notes, style: const TextStyle(fontSize: 13, color: Color(0xFF3E453C))),
                      ],
                      if (status != null || badge != null) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (status != null && w.statuses != null)
                              status == 'needed'
                                  ? Pill(w.statuses![status] ?? status,
                                      fg: const Color(0xFF92400E), bg: const Color(0xFFFDF0DF))
                                  : Pill(w.statuses![status] ?? status),
                            if (badge != null) Pill(badge, fg: Colors.white, bg: AppColors.green),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Επιλογές',
                  onSelected: (v) {
                    if (v == 'edit') {
                      _edit(r, name);
                    } else {
                      _delete(r, name);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Επεξεργασία')),
                    PopupMenuItem(value: 'delete', child: Text('Αφαίρεση από το σπίτι')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _addCard() {
    final w = widget;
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
          Text(w.addTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Labeled(
            '${w.itemLabel} *',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pick,
              child: InputDecorator(
                decoration: const InputDecoration(suffixIcon: Icon(Icons.search)),
                child: Text(
                  _picked == null ? 'Αναζήτηση στο αρχείο' : w.nameOf(_picked as T),
                  style: TextStyle(
                    fontSize: 16,
                    color: _picked == null ? AppColors.textMuted : AppColors.text,
                  ),
                ),
              ),
            ),
          ),
          Labeled(
            'Ποσότητα',
            child: TextField(controller: _qty, decoration: InputDecoration(hintText: w.quantityHint)),
          ),
          Labeled(
            'Σημειώσεις',
            child: TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: w.notesHint),
            ),
          ),
          if (w.statuses != null)
            Labeled(
              'Κατάσταση',
              child: SegmentedButton<String>(
                segments: [
                  for (final e in w.statuses!.entries) ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {_status ?? w.statuses!.keys.first},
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

// ---------------------------------------------------------------- Επεξεργασία

class _EditResult {
  _EditResult(this.quantity, this.notes, this.status);
  final String quantity;
  final String notes;
  final String? status;
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.title,
    required this.quantity,
    required this.notes,
    required this.status,
    required this.statuses,
    required this.quantityHint,
  });

  final String title;
  final String? quantity;
  final String? notes;
  final String? status;
  final Map<String, String>? statuses;
  final String quantityHint;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _qty = TextEditingController(text: widget.quantity);
  late final _notes = TextEditingController(text: widget.notes);
  late String? _status = widget.status ?? widget.statuses?.keys.first;

  @override
  void dispose() {
    _qty.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.statuses;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _qty,
              decoration: InputDecoration(labelText: 'Ποσότητα', hintText: widget.quantityHint),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Σημειώσεις'),
            ),
            if (st != null) ...[
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: [for (final e in st.entries) ButtonSegment(value: e.key, label: Text(e.value))],
                selected: {_status ?? st.keys.first},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _status = s.first;
                }),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Άκυρο')),
        TextButton(
          onPressed: () => Navigator.pop(context, _EditResult(_qty.text, _notes.text, _status)),
          child: const Text('Αποθήκευση'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Επιλογή από το αρχείο

class _CatalogPicker<T> extends StatefulWidget {
  const _CatalogPicker({super.key, required this.screen});
  final PropertyItemsScreen<T> screen;

  @override
  State<_CatalogPicker<T>> createState() => _CatalogPickerState<T>();
}

class _CatalogPickerState<T> extends State<_CatalogPicker<T>> {
  late Future<List<T>> _future = widget.screen.loadCatalog();
  String _query = '';

  Future<void> _createNew() async {
    final s = widget.screen;
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => s.newItemForm()),
    );
    if (created != true || !mounted) return;
    // Διαλέγουμε αυτόματα αυτό που μόλις δημιουργήθηκε.
    final rows = await db.from(s.catalogTable).select().order('created_at', ascending: false).limit(1);
    if (!mounted) return;
    if (rows.isNotEmpty) {
      Navigator.pop(context, s.fromCatalogMap(rows.first));
    } else {
      setState(() {
        _future = s.loadCatalog();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.screen;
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
                hint: 'Αναζήτηση',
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
                label: Text(s.newItemLabel),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<T>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return ErrorView(
                      error: snap.error,
                      onRetry: () => setState(() {
                        _future = s.loadCatalog();
                      }),
                    );
                  }
                  final q = normalizeGreek(_query);
                  final list = snap.data!
                      .where((it) => q.isEmpty || normalizeGreek('${s.nameOf(it)} ${s.subtitleOf(it) ?? ''}').contains(q))
                      .toList();
                  if (list.isEmpty) {
                    return EmptyState('Δεν βρέθηκε στο αρχείο.\nΠάτα «${s.newItemLabel}» για να το δημιουργήσεις.');
                  }
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, i) {
                      final it = list[i];
                      final sub = s.subtitleOf(it);
                      return ListTile(
                        leading: Icon(s.icon),
                        title: Text(s.nameOf(it)),
                        subtitle: (sub == null || sub.isEmpty) ? null : Text(sub),
                        onTap: () => Navigator.pop(context, it),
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
