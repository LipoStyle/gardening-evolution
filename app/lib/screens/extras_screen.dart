import 'package:flutter/material.dart';
// Μόνο το FilteringTextInputFormatter (το services.dart έχει κι αυτό μια κλάση TextInput).
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../models/extra_job.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/layout.dart';

/// Καρτέλα «Έξτρα»: πελάτες μιας φοράς, ανά μήνα, με μέτρημα.
class ExtrasScreen extends StatefulWidget {
  const ExtrasScreen({super.key});

  @override
  State<ExtrasScreen> createState() => _ExtrasScreenState();
}

class _ExtrasScreenState extends State<ExtrasScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<List<ExtraJob>> _future = loadExtrasOfMonth(_month);
  String? _busyId;

  Future<void> _reload() async {
    final f = loadExtrasOfMonth(_month);
    setState(() {
      _future = f;
    });
    await f;
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _future = loadExtrasOfMonth(_month);
    });
  }

  Future<void> _open({ExtraJob? extra}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ExtraFormScreen(extra: extra)),
    );
    if (changed == true) _reload();
  }

  Future<void> _setStatus(ExtraJob e, String status, String done) async {
    setState(() {
      _busyId = e.id;
    });
    try {
      await setExtraStatus(e, status);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      await _reload();
    } catch (err) {
      if (mounted) showError(context, err);
    } finally {
      if (mounted) {
        setState(() {
          _busyId = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Έξτρα'),
        actions: [AddAction(tooltip: 'Νέο έξτρα', onPressed: () => _open())],
      ),
      body: FutureBuilder<List<ExtraJob>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);
          final list = snap.data ?? const <ExtraJob>[];
          final loading = snap.connectionState != ConnectionState.done;
          final done = list.where((e) => e.status == 'done').toList();
          final scheduled = list.where((e) => e.status == 'scheduled').length;
          final income = done.fold<num>(0, (s, e) => s + (e.price ?? 0));
          final incomeLabel =
              income == income.roundToDouble() ? income.toInt().toString() : income.toStringAsFixed(2);

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Επιλογή μήνα
                Row(
                  children: [
                    IconButton.outlined(
                      tooltip: 'Προηγούμενος μήνας',
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        '${monthNames[_month.month - 1]} ${_month.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Επόμενος μήνας',
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Μέτρημα μήνα
                Row(
                  children: [
                    Expanded(child: _Stat(label: 'Έγιναν', value: loading ? '…' : '${done.length}')),
                    const SizedBox(width: 10),
                    Expanded(child: _Stat(label: 'Προγραμματισμένα', value: loading ? '…' : '$scheduled')),
                    const SizedBox(width: 10),
                    Expanded(child: _Stat(label: 'Έσοδα', value: loading ? '…' : '€$incomeLabel')),
                  ],
                ),
                const SizedBox(height: 20),

                if (loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (list.isEmpty)
                  const EmptyState('Κανένα έξτρα αυτόν τον μήνα.\nΠάτα το + για να βάλεις ένα.')
                else
                  for (final e in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ExtraCard(
                        extra: e,
                        showDate: true,
                        busy: _busyId == e.id,
                        onTap: () => _open(extra: e),
                        onDone: () => _setStatus(e, 'done', 'Μετρήθηκε ως ολοκληρωμένο'),
                        onCancel: () => _setStatus(e, 'cancelled', 'Ακυρώθηκε'),
                        onUndo: () => _setStatus(e, 'scheduled', 'Έγινε αναίρεση'),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Κάρτα (και για το Ημερολόγιο)

class ExtraCard extends StatelessWidget {
  const ExtraCard({
    super.key,
    required this.extra,
    required this.busy,
    required this.onTap,
    required this.onDone,
    required this.onCancel,
    required this.onUndo,
    this.showDate = false,
  });

  final ExtraJob extra;
  final bool busy;
  final bool showDate;
  final VoidCallback onTap;
  final VoidCallback onDone;
  final VoidCallback onCancel;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final e = extra;
    final sub = [e.location, e.job].whereType<String>().join(' · ');
    final (fg, bg) = e.statusColors;
    final faded = e.status == 'cancelled';

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            child: Opacity(
              opacity: faded ? 0.55 : 1,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: showDate ? 56 : 48,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showDate)
                            Text('${e.scheduledAt.day} ${monthShort[e.scheduledAt.month - 1]}',
                                style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                          Text(formatTime(e.scheduledAt),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(color: extraColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(e.customerName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                              ),
                              const SizedBox(width: 6),
                              const Pill('Έξτρα', fg: extraColor, bg: Color(0xFFFEF3C7)),
                            ],
                          ),
                          if (sub.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(sub,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                          ],
                        ],
                      ),
                    ),
                    if (e.priceLabel != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(e.priceLabel!,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                    const Icon(Icons.chevron_right, color: Color(0xFF8A9286)),
                  ],
                ),
              ),
            ),
          ),
          if (busy)
            const LinearProgressIndicator(minHeight: 2)
          else
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEF0EB)))),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: e.isScheduled
                  ? Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onDone,
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Έγινε'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onCancel,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: BorderSide(color: AppColors.danger.withValues(alpha: 0.35)),
                              minimumSize: const Size(0, 40),
                              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Ακύρωση'),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Pill(e.statusLabel, fg: fg, bg: bg),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: onUndo,
                          icon: const Icon(Icons.undo, size: 18),
                          label: const Text('Αναίρεση'),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Φόρμα

class ExtraFormScreen extends StatefulWidget {
  const ExtraFormScreen({super.key, this.extra, this.date});
  final ExtraJob? extra;
  final DateTime? date; // προεπιλεγμένη μέρα για νέο έξτρα (π.χ. από το Ημερολόγιο)

  @override
  State<ExtraFormScreen> createState() => _ExtraFormScreenState();
}

class _ExtraFormScreenState extends State<ExtraFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.extra?.customerName);
  late final _mobile = TextEditingController(text: widget.extra?.mobile);
  late final _location = TextEditingController(text: widget.extra?.location);
  late final _job = TextEditingController(text: widget.extra?.job);
  late final _notes = TextEditingController(text: widget.extra?.notes);
  late final _price = TextEditingController(
    text: widget.extra?.price == null
        ? null
        : (widget.extra!.price! == widget.extra!.price!.roundToDouble()
            ? widget.extra!.price!.toInt().toString()
            : widget.extra!.price!.toString()),
  );
  late DateTime _day = widget.extra?.scheduledAt ?? widget.date ?? DateTime.now();
  late TimeOfDay _time = widget.extra == null
      ? const TimeOfDay(hour: 9, minute: 0)
      : TimeOfDay.fromDateTime(widget.extra!.scheduledAt);
  late String _status = widget.extra?.status ?? 'scheduled';
  bool _saving = false;

  bool get _isNew => widget.extra?.id == null;

  @override
  void dispose() {
    for (final c in [_name, _mobile, _location, _job, _notes, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
    });
    final data = ExtraJob(
      customerName: _name.text.trim(),
      mobile: nullIfEmpty(_mobile.text.replaceAll(' ', '')),
      location: nullIfEmpty(_location.text),
      job: nullIfEmpty(_job.text),
      notes: nullIfEmpty(_notes.text),
      price: num.tryParse(_price.text.trim().replaceAll(',', '.')),
      scheduledAt: DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute),
      status: _status,
    ).toMap();
    try {
      if (_isNew) {
        await db.from('extra_jobs').insert(data);
      } else {
        await db.from('extra_jobs').update(data).eq('id', widget.extra!.id!);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
        });
        showError(context, e);
      }
    }
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context, 'έξτρα')) return;
    try {
      await db.from('extra_jobs').delete().eq('id', widget.extra!.id!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέο έξτρα' : 'Έξτρα')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextInput(label: 'Όνομα πελάτη', controller: _name, hint: 'π.χ. Γιώργος Παππάς', required: true),
            Labeled(
              'Κινητό',
              child: TextFormField(
                controller: _mobile,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
                decoration: const InputDecoration(hintText: 'π.χ. +306912345678'),
              ),
            ),
            TextInput(label: 'Περιοχή / διεύθυνση', controller: _location, hint: 'π.χ. Ιτέα'),
            DateInput(label: 'Ημερομηνία', value: _day, onChanged: (v) => setState(() {
              _day = v ?? _day;
            })),
            Labeled(
              'Ώρα',
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: _time);
                  if (t != null) {
                    setState(() {
                      _time = t;
                    });
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.schedule, size: 20)),
                  child: Text('${two(_time.hour)}:${two(_time.minute)}', style: const TextStyle(fontSize: 16)),
                ),
              ),
            ),
            TextInput(label: 'Δουλειά', controller: _job, hint: 'π.χ. Καθαρισμός οικοπέδου', lines: 2),
            Labeled(
              'Τιμή (€, προαιρετικά)',
              child: TextFormField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(hintText: 'π.χ. 80'),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return num.tryParse(t.replaceAll(',', '.')) == null ? 'Μη έγκυρο ποσό' : null;
                },
              ),
            ),
            TextInput(label: 'Σημειώσεις', controller: _notes, lines: 3),
            if (!_isNew)
              Labeled(
                'Κατάσταση',
                child: SegmentedButton<String>(
                  segments: [
                    for (final e in extraStatuses.entries) ButtonSegment(value: e.key, label: Text(e.value)),
                  ],
                  selected: {_status},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() {
                    _status = s.first;
                  }),
                ),
              ),
            FormButtons(saving: _saving, onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      )),
    );
  }
}
