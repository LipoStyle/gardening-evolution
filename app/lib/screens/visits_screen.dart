import 'package:flutter/material.dart';

import '../models/client.dart';
import '../services/visits.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Ιστορικό επισκέψεων ενός πελάτη ανά μήνα, με χειροκίνητη προσθήκη
/// και διαγραφή. Επιστρέφει true αν άλλαξε κάτι.
class VisitsScreen extends StatefulWidget {
  const VisitsScreen({super.key, required this.client});
  final Client client;

  @override
  State<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends State<VisitsScreen> {
  late Future<List<VisitMonth>> _future = loadVisitMonths(widget.client.id);
  bool _changed = false;
  bool _busy = false;

  Future<void> _reload() async {
    final f = loadVisitMonths(widget.client.id);
    setState(() {
      _future = f;
    });
    await f;
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
    });
    try {
      await action();
      _changed = true;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  /// Καταγραφή επίσκεψης για οποιαδήποτε μέρα. Μπαίνει στον μήνα της μέρας
  /// που διάλεξες, άρα διορθώνεις και παλιούς μήνες.
  Future<void> _add({DateTime? inMonth}) async {
    final now = DateTime.now();
    var initial = now;
    if (inMonth != null && !(inMonth.year == now.year && inMonth.month == now.month)) {
      initial = DateTime(inMonth.year, inMonth.month + 1, 0); // τελευταία μέρα εκείνου του μήνα
    }
    final date = await showDatePicker(
      context: context,
      helpText: 'Ημερομηνία επίσκεψης',
      initialDate: initial,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
    );
    if (date == null) return;
    await _run(
      () => addCompletedVisit(widget.client.id, date, allowDuplicate: true),
      'Καταγράφηκε επίσκεψη: ${formatDate(date)}',
    );
  }

  Future<void> _remove(VisitMonth vm, String date) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Διαγραφή επίσκεψης $date;'),
        content: const Text('Η επίσκεψη θα αφαιρεθεί από το σύνολο του μήνα (και στο site).'),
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
    if (ok != true) return;
    await _run(() => removeVisitDate(vm, date), 'Η επίσκεψη $date αφαιρέθηκε');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    final target = c.maxVisits ?? 0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Επισκέψεις'),
          actions: [AddAction(tooltip: 'Καταγραφή επίσκεψης', onPressed: _busy ? () {} : () => _add())],
        ),
        body: FutureBuilder<List<VisitMonth>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);
            final months = snap.data!;

            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('${c.fullName} · στόχος $target ${target == 1 ? 'επίσκεψη' : 'επισκέψεις'} τον μήνα',
                      style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
                  if (_busy) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(minHeight: 2),
                  ],
                  const SizedBox(height: 16),
                  for (final vm in months)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _MonthCard(
                        vm: vm,
                        target: target,
                        enabled: !_busy,
                        onAdd: () => _add(inMonth: vm.month),
                        onRemove: (d) => _remove(vm, d),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.vm,
    required this.target,
    required this.enabled,
    required this.onAdd,
    required this.onRemove,
  });

  final VisitMonth vm;
  final int target;
  final bool enabled;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final done = vm.dates.length;
    final progress = target == 0 ? 0.0 : (done / target).clamp(0.0, 1.0);
    final complete = target > 0 && done >= target;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('${monthNames[vm.month.month - 1]} ${vm.month.year}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        if (vm.isCurrent) ...[const SizedBox(width: 8), const Pill('Τρέχων')],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$done / $target ${complete ? '· ολοκληρώθηκε' : 'επισκέψεις'}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: complete ? FontWeight.w600 : FontWeight.w400,
                        color: complete ? AppColors.green : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: enabled ? onAdd : null,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Επίσκεψη'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  side: const BorderSide(color: AppColors.inputBorder),
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.border,
              color: AppColors.green,
            ),
          ),
          if (vm.dates.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in vm.dates)
                  InputChip(
                    avatar: const Icon(Icons.check, size: 16, color: AppColors.green),
                    label: Text(d),
                    backgroundColor: AppColors.greenSoft,
                    side: BorderSide.none,
                    deleteIcon: const Icon(Icons.close, size: 16),
                    deleteButtonTooltipMessage: 'Διαγραφή επίσκεψης',
                    onDeleted: enabled ? () => onRemove(d) : null,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
