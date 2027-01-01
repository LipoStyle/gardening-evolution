import 'package:flutter/material.dart';

import '../models/client.dart';
import '../models/extra_job.dart';
import '../models/inventory.dart';
import '../services/visits.dart';
import 'extras_screen.dart' show ExtraCard, ExtraFormScreen;
import 'visit_log_screen.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/layout.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final DateTime _today = DateTime.now();
  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = DateTime(_today.year, _today.month, _today.day);
  late Future<(List<Appointment>, List<ExtraJob>)> _future = _load();

  Future<(List<Appointment>, List<ExtraJob>)> _load() async {
    final from = DateTime(_month.year, _month.month);
    final to = DateTime(_month.year, _month.month + 1);
    final rows = await db
        .from('appointments')
        .select('*, clients(*)')
        .gte('starts_at', from.toUtc().toIso8601String())
        .lt('starts_at', to.toUtc().toIso8601String())
        .order('starts_at');
    // Τα «Έξτρα»: αν ο πίνακας δεν έχει δημιουργηθεί ακόμα, απλώς δεν εμφανίζονται.
    List<ExtraJob> extras;
    try {
      extras = await loadExtrasOfMonth(_month);
    } catch (_) {
      extras = const [];
    }
    return (rows.map(Appointment.fromMap).toList(), extras);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() { _future = f; });
    await f;
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      // Επιλεγμένη μέρα: σήμερα αν είναι αυτός ο μήνας, αλλιώς η 1η.
      _selected = (_month.year == _today.year && _month.month == _today.month)
          ? DateTime(_today.year, _today.month, _today.day)
          : _month;
      _future = _load();
    });
  }

  String? _busyId; // ραντεβού που ενημερώνεται αυτή τη στιγμή

  Future<void> _run(Appointment a, Future<void> Function() action, String done) async {
    setState(() {
      _busyId = a.id;
    });
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      }
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _busyId = null;
        });
      }
    }
  }

  /// Επισκέφθηκα + πρόταση να γραφτεί αμέσως τι έγινε στο ιστορικό.
  Future<void> _markVisited(Appointment a) async {
    setState(() {
      _busyId = a.id;
    });
    try {
      await markVisited(a);
      await _reload();
      if (!mounted) return;
      final client = a.client;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Η επίσκεψη μετρήθηκε στον μήνα του πελάτη'),
          duration: const Duration(seconds: 6),
          action: client == null
              ? null
              : SnackBarAction(
                  label: 'Γράψε τι έγινε',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => VisitLogScreen(
                        client: client,
                        initialDate: a.startsAt,
                        initialTasks: [if ((a.job ?? '').isNotEmpty) a.job!],
                      ),
                    ),
                  ),
                ),
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _busyId = null;
        });
      }
    }
  }

  Future<void> _postpone(Appointment a) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      helpText: 'Νέα ημερομηνία',
      initialDate: a.startsAt.add(const Duration(days: 7)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      helpText: 'Νέα ώρα',
      initialTime: TimeOfDay.fromDateTime(a.startsAt),
    );
    if (time == null) return;
    final newStart = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    await _run(a, () => postpone(a, newStart),
        'Μεταφέρθηκε: ${formatDate(newStart)} στις ${formatTime(newStart)}');
  }

  /// Το «+»: ραντεβού πελάτη ή έξτρα δουλειά.
  Future<void> _chooseNew() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Ραντεβού πελάτη'),
              subtitle: const Text('Για πελάτη με συνδρομή'),
              onTap: () => Navigator.pop(ctx, 'appt'),
            ),
            ListTile(
              leading: const Icon(Icons.bolt_outlined, color: extraColor),
              title: const Text('Έξτρα δουλειά'),
              subtitle: const Text('Πελάτης μιας φοράς, χωρίς συνδρομή'),
              onTap: () => Navigator.pop(ctx, 'extra'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == 'appt') {
      _openForm();
    } else if (choice == 'extra') {
      _openExtra();
    }
  }

  Future<void> _openExtra({ExtraJob? extra}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ExtraFormScreen(extra: extra, date: _selected)),
    );
    if (changed == true) _reload();
  }

  Future<void> _setExtra(ExtraJob e, String status, String done) async {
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

  Future<void> _openForm({Appointment? appt}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AppointmentFormScreen(appointment: appt, date: _selected)),
    );
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ημερολόγιο'),
        actions: [AddAction(tooltip: 'Νέο ραντεβού ή έξτρα', onPressed: _chooseNew)],
      ),
      body: FutureBuilder<(List<Appointment>, List<ExtraJob>)>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);
          final (appts, extras) = snap.data ?? (const <Appointment>[], const <ExtraJob>[]);
          final byDay = <int, List<Appointment>>{};
          // Όσο φορτώνει άλλος μήνας, το snap κρατά ακόμα τα παλιά δεδομένα:
          // δείχνουμε μόνο ό,τι ανήκει στον μήνα που βλέπεις.
          bool inMonth(DateTime d) => d.year == _month.year && d.month == _month.month;
          for (final a in appts.where((a) => inMonth(a.startsAt))) {
            byDay.putIfAbsent(a.startsAt.day, () => []).add(a);
          }
          final extrasByDay = <int, List<ExtraJob>>{};
          for (final e in extras.where((e) => inMonth(e.scheduledAt))) {
            extrasByDay.putIfAbsent(e.scheduledAt.day, () => []).add(e);
          }
          final dayAppts = byDay[_selected.day] ?? const <Appointment>[];
          final dayExtras = extrasByDay[_selected.day] ?? const <ExtraJob>[];
          // Ραντεβού και έξτρα της μέρας μαζί, με σειρά ώρας.
          final dayItems = <(DateTime, Widget)>[
            for (final a in dayAppts)
              (
                a.startsAt,
                _AppointmentCard(
                  appt: a,
                  busy: _busyId == a.id,
                  onTap: () => _openForm(appt: a),
                  onVisited: () => _markVisited(a),
                  onPostpone: () => _postpone(a),
                  onCancel: () => _run(a, () => markCancelled(a), 'Το ραντεβού ακυρώθηκε'),
                  onUndo: () => _run(a, () => undoStatus(a), 'Έγινε αναίρεση'),
                ),
              ),
            for (final e in dayExtras)
              (
                e.scheduledAt,
                ExtraCard(
                  extra: e,
                  busy: _busyId == e.id,
                  onTap: () => _openExtra(extra: e),
                  onDone: () => _setExtra(e, 'done', 'Το έξτρα μετρήθηκε ως ολοκληρωμένο'),
                  onCancel: () => _setExtra(e, 'cancelled', 'Το έξτρα ακυρώθηκε'),
                  onUndo: () => _setExtra(e, 'scheduled', 'Έγινε αναίρεση'),
                ),
              ),
          ]..sort((x, y) => x.$1.compareTo(y.$1));
          final loading = snap.connectionState != ConnectionState.done;

          return LayoutBuilder(builder: (context, constraints) {
            // Σε μεγάλη οθόνη: ο μήνας αριστερά σε κάρτα, η μέρα δεξιά.
            final wide = constraints.maxWidth >= 900;
            final wideCard = wide
                ? BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  )
                : const BoxDecoration(color: AppColors.surface);
            final monthPanel = Container(
              decoration: wideCard,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final w in weekdayShort)
                        Expanded(
                          child: Text(w,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _MonthGrid(
                    month: _month,
                    today: _today,
                    selected: _selected,
                    byDay: byDay,
                    extrasByDay: extrasByDay,
                    onPick: (d) => setState(() => _selected = d),
                  ),
                ],
              ),
            );
            final dayList = RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatDayTitle(_selected) + (sameDay(_selected, _today) ? ' · Σήμερα' : ''),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text('${dayItems.length} ραντεβού',
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (dayItems.isEmpty)
                    const EmptyState('Κανένα ραντεβού αυτή τη μέρα')
                  else
                    for (final (_, card) in dayItems)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: card,
                      ),
                ],
              ),
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                    child: SizedBox(width: 420, child: monthPanel),
                  ),
                  Expanded(child: dayList),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                monthPanel,
                const Divider(height: 1, color: AppColors.border),
                Expanded(child: dayList),
              ],
            );
          });
        },
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.byDay,
    required this.extrasByDay,
    required this.onPick,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final Map<int, List<Appointment>> byDay;
  final Map<int, List<ExtraJob>> extrasByDay;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final blanks = DateTime(month.year, month.month, 1).weekday - 1; // Δευτέρα πρώτη
    final cells = <int?>[
      ...List<int?>.filled(blanks, null),
      for (var d = 1; d <= daysInMonth; d++) d,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Column(
      children: [
        for (var row = 0; row < cells.length ~/ 7; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: _dayCell(cells[row * 7 + col]),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dayCell(int? day) {
    if (day == null) return const SizedBox(height: 48);
    final date = DateTime(month.year, month.month, day);
    final isSel = sameDay(date, selected);
    final isToday = sameDay(date, today);
    final appts = byDay[day] ?? const <Appointment>[];
    final extras = extrasByDay[day] ?? const <ExtraJob>[];
    // Χρώματα τελιτσών: πελάτες με το χρώμα τους, έξτρα με το δικό τους. Μέχρι 3.
    final dotColors = <Color>[
      for (final a in appts.where((x) => x.isActive)) a.client?.color ?? AppColors.textMuted,
      for (final _ in extras.where((x) => x.isActive)) extraColor,
    ].take(3).toList();

    return Semantics(
      button: true,
      label: '$day ${monthNamesGenitive[month.month - 1]}, ${appts.length + extras.length} ραντεβού',
      child: Material(
        color: isSel ? AppColors.green : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: (isSel || isToday) ? AppColors.green : AppColors.border,
            width: 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onPick(date),
          child: SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: (isSel || isToday) ? FontWeight.w700 : FontWeight.w500,
                    color: isSel ? Colors.white : AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 7,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Τελίτσες μόνο για ενεργά ραντεβού (όχι αναβληθέντα/ακυρωμένα).
                      for (final dotColor in dotColors)
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                            border: isSel ? Border.all(color: Colors.white, width: 1.2) : null,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appt,
    required this.busy,
    required this.onTap,
    required this.onVisited,
    required this.onPostpone,
    required this.onCancel,
    required this.onUndo,
  });

  final Appointment appt;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onVisited;
  final VoidCallback onPostpone;
  final VoidCallback onCancel;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final c = appt.client;
    final sub = [c?.cityLabel, appt.job].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    final faded = appt.status == 'postponed' || appt.status == 'cancelled';
    final (fg, bg) = appt.statusColors;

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
                      width: 48,
                      child: Text(formatTime(appt.startsAt),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            decoration: appt.status == 'cancelled' ? TextDecoration.lineThrough : null,
                          )),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: c?.color ?? AppColors.textMuted, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c?.fullName ?? 'Άγνωστος πελάτης',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
              child: appt.isScheduled
                  ? Row(
                      children: [
                        Expanded(
                          // Πιο φαρδύ: στο κινητό η λέξη έσπαγε σε δύο γραμμές.
                          flex: 3,
                          child: FilledButton.icon(
                            onPressed: onVisited,
                            icon: const Icon(Icons.check, size: 18),
                            label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Επισκέφθηκα')),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: _SmallOutlined(
                            label: 'Αναβολή',
                            color: const Color(0xFF92400E),
                            onPressed: onPostpone,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: _SmallOutlined(
                            label: 'Ακύρωση',
                            color: AppColors.danger,
                            onPressed: onCancel,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Pill(appt.statusLabel, fg: fg, bg: bg),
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

class _SmallOutlined extends StatelessWidget {
  const _SmallOutlined({required this.label, required this.color, required this.onPressed});
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.35)),
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(label),
    );
  }
}

// ---------------------------------------------------------------- Φόρμα ραντεβού

class AppointmentFormScreen extends StatefulWidget {
  const AppointmentFormScreen({super.key, this.appointment, required this.date, this.clientId, this.job});
  final Appointment? appointment;
  final DateTime date; // προεπιλεγμένη μέρα για νέο ραντεβού
  final String? clientId; // προεπιλεγμένος πελάτης για νέο ραντεβού
  final String? job; // προσυμπληρωμένη δουλειά (π.χ. από τις Εκκρεμείς δουλειές)

  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _job = TextEditingController(text: widget.appointment?.job ?? widget.job);
  late final _notes = TextEditingController(text: widget.appointment?.notes);
  late String? _clientId = widget.appointment?.clientId ?? widget.clientId;
  late DateTime _day = widget.appointment?.startsAt ?? widget.date;
  late TimeOfDay _time = widget.appointment == null
      ? const TimeOfDay(hour: 9, minute: 0)
      : TimeOfDay.fromDateTime(widget.appointment!.startsAt);
  bool _saving = false;
  late final Future<List<Client>> _clients =
      db.from('clients').select().order('name').then((r) => r.map(Client.fromMap).toList());

  static const _quickJobs = ['Κλάδεμα', 'Κούρεμα γκαζόν', 'Ψεκασμός', 'Λίπανση', 'Καθαρισμός κήπου', 'Πότισμα'];

  bool get _isNew => widget.appointment?.id == null;

  @override
  void dispose() {
    _job.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_clientId == null) {
      showError(context, 'Διάλεξε πελάτη');
      return;
    }
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final startsAt = DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute);
    final data = Appointment(
      clientId: _clientId!,
      startsAt: startsAt,
      job: nullIfEmpty(_job.text),
      notes: nullIfEmpty(_notes.text),
    ).toMap();
    try {
      if (_isNew) {
        await db.from('appointments').insert(data);
      } else {
        final old = widget.appointment!;
        await db.from('appointments').update(data).eq('id', old.id!);
        // Αν η επίσκεψη είχε ήδη μετρηθεί, το μέτρημα ακολουθεί τη νέα μέρα/πελάτη.
        if (old.status == 'visited' && (old.clientId != _clientId || !sameDay(old.startsAt, startsAt))) {
          await removeCompletedVisit(old.clientId, old.startsAt);
          await addCompletedVisit(_clientId!, startsAt);
        }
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
    if (!await confirmDelete(context, 'ραντεβού')) return;
    try {
      await db.from('appointments').delete().eq('id', widget.appointment!.id!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Νέο ραντεβού' : 'Ραντεβού')),
      body: FormWidth(child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<List<Client>>(
              future: _clients,
              builder: (context, snap) {
                final list = snap.data ?? const <Client>[];
                return DropdownInput<String>(
                  label: 'Πελάτης *',
                  value: list.any((c) => c.id == _clientId) ? _clientId : null,
                  items: [
                    (null, snap.hasData ? 'Διάλεξε πελάτη' : 'Φόρτωση…'),
                    for (final c in list) (c.id, '${c.fullName} · ${c.cityLabel}'),
                  ],
                  onChanged: (v) => setState(() => _clientId = v),
                );
              },
            ),
            DateInput(
              label: 'Ημερομηνία',
              value: _day,
              onChanged: (v) => setState(() => _day = v ?? _day),
            ),
            Labeled(
              'Ώρα',
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: _time);
                  if (t != null) setState(() => _time = t);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.schedule, size: 20)),
                  child: Text('${two(_time.hour)}:${two(_time.minute)}', style: const TextStyle(fontSize: 16)),
                ),
              ),
            ),
            TextInput(
              label: 'Δουλειά',
              controller: _job,
              hint: 'Γράψε ελεύθερα ή πάτα μια από τις παρακάτω',
              lines: 2,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final j in _quickJobs)
                    ActionChip(
                      label: Text(j),
                      // Προσθέτει τη δουλειά στο κείμενο αντί να το σβήνει.
                      onPressed: () => setState(() {
                        final t = _job.text.trim();
                        _job.text = t.isEmpty ? j : '$t, $j';
                      }),
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.inputBorder),
                    ),
                ],
              ),
            ),
            TextInput(
              label: 'Σημειώσεις',
              controller: _notes,
              hint: 'Ό,τι θέλεις να θυμάσαι για αυτή την επίσκεψη',
              lines: 4,
            ),
            FormButtons(saving: _saving, onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      )),
    );
  }
}
