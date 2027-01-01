import 'package:flutter/material.dart';

import '../models/client.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'calendar_screen.dart' show AppointmentFormScreen;

/// Εκκρεμείς δουλειές ενός κτήματος (πίνακας client_jobs, ίδιος με το site).
/// Επιστρέφει true αν άλλαξε κάτι.
class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key, required this.client});
  final Client client;

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  final _input = TextEditingController();
  late Future<List<Map<String, dynamic>>> _future = _load();
  bool _changed = false;
  bool _adding = false;

  Future<List<Map<String, dynamic>>> _load() =>
      db.from('client_jobs').select().eq('client_id', widget.client.id).order('created_at');

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    await f;
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _adding = true;
    });
    try {
      await db.from('client_jobs').insert({'client_id': widget.client.id, 'text': text});
      _input.clear();
      _changed = true;
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _adding = false;
        });
      }
    }
  }

  /// «Έγινε»: η δουλειά φεύγει από τη λίστα, με Αναίρεση για λίγα δευτερόλεπτα.
  Future<void> _done(Map<String, dynamic> job) async {
    try {
      await db.from('client_jobs').delete().eq('id', job['id'] as String);
      _changed = true;
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Έγινε: ${job['text']}'),
          action: SnackBarAction(
            label: 'Αναίρεση',
            onPressed: () async {
              try {
                await db.from('client_jobs').insert({
                  'client_id': widget.client.id,
                  'text': job['text'],
                  'created_at': job['created_at'],
                });
                if (mounted) await _reload();
              } catch (e) {
                if (mounted) showError(context, e);
              }
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _edit(Map<String, dynamic> job) async {
    final text = await showTextDialog(
      context,
      title: 'Επεξεργασία δουλειάς',
      initial: job['text']?.toString(),
      multiline: true,
    );
    if (text == null || text.trim().isEmpty) return;
    try {
      await db.from('client_jobs').update({'text': text.trim()}).eq('id', job['id'] as String);
      _changed = true;
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete(Map<String, dynamic> job) async {
    if (!await confirmDelete(context, 'δουλειάς')) return;
    try {
      await db.from('client_jobs').delete().eq('id', job['id'] as String);
      _changed = true;
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// Ανοίγει νέο ραντεβού για τον πελάτη με τη δουλειά ήδη γραμμένη.
  Future<void> _schedule(Map<String, dynamic> job) async {
    final now = DateTime.now();
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AppointmentFormScreen(
          date: DateTime(now.year, now.month, now.day),
          clientId: widget.client.id,
          job: job['text']?.toString(),
        ),
      ),
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Το ραντεβού μπήκε στο ημερολόγιο')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Εκκρεμείς δουλειές')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.client.fullName, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
            const SizedBox(height: 12),

            // Νέα δουλειά
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Νέα δουλειά', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'π.χ. Κλάδεμα ψηλών φοινίκων πριν τον χειμώνα',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _adding ? null : _add,
                    icon: const Icon(Icons.add),
                    label: const Text('Προσθήκη'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ],
              ),
            ),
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
                final jobs = snap.data!;
                if (jobs.isEmpty) return const EmptyState('Καμία εκκρεμής δουλειά σε αυτό το κτήμα');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${jobs.length} ${jobs.length == 1 ? 'ΕΚΚΡΕΜΗΣ ΔΟΥΛΕΙΑ' : 'ΕΚΚΡΕΜΕΙΣ ΔΟΥΛΕΙΕΣ'}',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 10),
                    for (final j in jobs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _JobCard(
                          job: j,
                          onDone: () => _done(j),
                          onSchedule: () => _schedule(j),
                          onEdit: () => _edit(j),
                          onDelete: () => _delete(j),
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
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.onDone,
    required this.onSchedule,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> job;
  final VoidCallback onDone;
  final VoidCallback onSchedule;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse((job['created_at'] ?? '').toString())?.toLocal();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: 'Έγινε',
            onPressed: onDone,
            icon: const Icon(Icons.radio_button_unchecked, color: AppColors.green),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${job['text'] ?? ''}', style: const TextStyle(fontSize: 15, height: 1.35)),
                  if (created != null) ...[
                    const SizedBox(height: 4),
                    Text('Προστέθηκε ${formatDate(created)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ],
                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Επιλογές',
            onSelected: (v) {
              switch (v) {
                case 'schedule':
                  onSchedule();
                case 'edit':
                  onEdit();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'schedule',
                child: ListTile(leading: Icon(Icons.event_outlined), title: Text('Κλείσε ραντεβού')),
              ),
              PopupMenuItem(
                value: 'edit',
                child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Επεξεργασία')),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Διαγραφή')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
