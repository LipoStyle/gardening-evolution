import 'package:flutter/material.dart';

import '../models/client.dart';
import '../services/visits.dart' show parseVisitDate, visitDateValue;
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Ημερολόγιο εργασιών: τι έγινε σε κάθε επίσκεψη (πίνακας client_calendar_logs,
/// ίδιος με το site). Επιστρέφει true αν άλλαξε κάτι.
class VisitLogScreen extends StatefulWidget {
  const VisitLogScreen({super.key, required this.client, this.initialDate, this.initialTasks = const []});
  final Client client;

  /// Για άνοιγμα από το «Επισκέφθηκα» του ημερολογίου: η μέρα και η δουλειά
  /// του ραντεβού μπαίνουν έτοιμες στη φόρμα.
  final DateTime? initialDate;
  final List<String> initialTasks;

  @override
  State<VisitLogScreen> createState() => _VisitLogScreenState();
}

class _VisitLogScreenState extends State<VisitLogScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  bool _changed = false;
  bool _saving = false;

  // Φόρμα
  late DateTime _date = widget.initialDate ?? DateTime.now();
  late final List<String> _tasks = [...widget.initialTasks];
  final _taskInput = TextEditingController();
  final _taskFocus = FocusNode();
  String? _editingId; // != null όταν διορθώνουμε υπάρχουσα εγγραφή

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db.from('client_calendar_logs').select().eq('client_id', widget.client.id);
    // Νεότερη επίσκεψη πρώτη (η ημερομηνία είναι κείμενο "15/11/26").
    rows.sort((a, b) {
      final da = parseVisitDate('${a['visit_date']}') ?? DateTime(0);
      final dbb = parseVisitDate('${b['visit_date']}') ?? DateTime(0);
      final c = dbb.compareTo(da);
      return c != 0 ? c : '${b['created_at']}'.compareTo('${a['created_at']}');
    });
    return rows;
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    await f;
  }

  @override
  void dispose() {
    _taskInput.dispose();
    _taskFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _addTask() {
    final t = _taskInput.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _tasks.add(t);
      _taskInput.clear();
    });
    _taskFocus.requestFocus(); // έτοιμο για την επόμενη δουλειά
  }

  void _resetForm() {
    setState(() {
      _editingId = null;
      _date = DateTime.now();
      _tasks.clear();
      _taskInput.clear();
    });
  }

  Future<void> _save() async {
    // Ό,τι έμεινε γραμμένο στο πεδίο μετράει κι αυτό.
    final pending = _taskInput.text.trim();
    final tasks = [..._tasks, if (pending.isNotEmpty) pending];
    if (tasks.isEmpty) {
      showError(context, 'Γράψε τουλάχιστον μία δουλειά');
      return;
    }
    setState(() {
      _saving = true;
    });
    final data = {'visit_date': visitDateValue(_date), 'tasks_done': tasks};
    try {
      if (_editingId == null) {
        await db.from('client_calendar_logs').insert({...data, 'client_id': widget.client.id});
      } else {
        await db.from('client_calendar_logs').update(data).eq('id', _editingId!);
      }
      _changed = true;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Αποθηκεύτηκε: ${formatDate(_date)}')),
        );
      }
      _resetForm();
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

  void _startEdit(Map<String, dynamic> row) {
    setState(() {
      _editingId = row['id'] as String;
      _date = parseVisitDate('${row['visit_date']}') ?? DateTime.now();
      _tasks
        ..clear()
        ..addAll(((row['tasks_done'] as List?) ?? const []).map((e) => e.toString()));
      _taskInput.clear();
    });
    _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    if (!await confirmDelete(context, 'εγγραφής ${row['visit_date']}')) return;
    try {
      await db.from('client_calendar_logs').delete().eq('id', row['id'] as String);
      _changed = true;
      if (_editingId == row['id']) _resetForm();
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  final _scroll = ScrollController();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Ιστορικό επισκέψεων')),
        body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.client.fullName, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
            const SizedBox(height: 12),
            _formCard(),
            const SizedBox(height: 24),
            const Text('ΠΡΟΗΓΟΥΜΕΝΕΣ ΕΠΙΣΚΕΨΕΙΣ',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: AppColors.textMuted)),
            const SizedBox(height: 10),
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
                if (rows.isEmpty) return const EmptyState('Δεν έχει καταγραφεί ακόμα καμία επίσκεψη');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LogCard(
                          row: r,
                          editing: _editingId == r['id'],
                          onEdit: () => _startEdit(r),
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

  Widget _formCard() {
    final editing = _editingId != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: editing ? AppColors.green : AppColors.border, width: editing ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(editing ? 'Διόρθωση επίσκεψης' : 'Τι έγινε σε αυτή την επίσκεψη',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              if (editing) TextButton(onPressed: _resetForm, child: const Text('Άκυρο')),
            ],
          ),
          const SizedBox(height: 12),
          DateInput(
            label: 'Ημερομηνία επίσκεψης',
            value: _date,
            onChanged: (v) => setState(() {
              _date = v ?? _date;
            }),
          ),
          Labeled(
            'Δουλειές',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _taskInput,
                    focusNode: _taskFocus,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTask(),
                    decoration: const InputDecoration(hintText: 'π.χ. Κούρεμα γκαζόν'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Προσθήκη δουλειάς',
                  onPressed: _addTask,
                  style: IconButton.styleFrom(
                    fixedSize: const Size(52, 52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          if (_tasks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  for (var i = 0; i < _tasks.length; i++)
                    Row(
                      children: [
                        const Icon(Icons.check, size: 18, color: AppColors.green),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_tasks[i], style: const TextStyle(fontSize: 15))),
                        IconButton(
                          tooltip: 'Αφαίρεση',
                          icon: const Icon(Icons.close, size: 18, color: AppColors.textMuted),
                          onPressed: () => setState(() {
                            _tasks.removeAt(i);
                          }),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(editing ? 'Αποθήκευση αλλαγών' : 'Αποθήκευση επίσκεψης'),
          ),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.row, required this.editing, required this.onEdit, required this.onDelete});
  final Map<String, dynamic> row;
  final bool editing;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tasks = ((row['tasks_done'] as List?) ?? const []).map((e) => e.toString()).toList();
    final date = parseVisitDate('${row['visit_date']}');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: editing ? AppColors.green : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pill('${row['visit_date'] ?? ''}'),
              if (date != null) ...[
                const SizedBox(width: 8),
                Text(weekdayNames[date.weekday - 1],
                    style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
              ],
              const Spacer(),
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
                  PopupMenuItem(value: 'edit', child: Text('Διόρθωση')),
                  PopupMenuItem(value: 'delete', child: Text('Διαγραφή')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final t in tasks)
            Padding(
              padding: const EdgeInsets.only(right: 12, bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 7),
                    child: Icon(Icons.circle, size: 6, color: AppColors.green),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t, style: const TextStyle(fontSize: 15, height: 1.35))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
