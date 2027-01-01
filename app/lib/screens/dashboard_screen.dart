import 'package:flutter/material.dart';

import '../models/extra_job.dart';
import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/user.dart';
import '../widgets/common.dart' show db;

/// Η πρώτη σελίδα σε μεγάλη οθόνη: σύνοψη της δουλειάς και γρήγορη πρόσβαση.
/// Οι αριθμοί σε [onOpenSection] είναι οι θέσεις στο πλαϊνό μενού.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onOpenSection});
  final ValueChanged<int> onOpenSection;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final Future<List<Map<String, dynamic>>> _clients = db.from('clients').select('subscription');
  late final Future<List<Appointment>> _today = _loadToday();
  late final Future<int?> _extrasDone = _countExtras();

  Future<List<Appointment>> _loadToday() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final to = DateTime(now.year, now.month, now.day + 1);
    final rows = await db
        .from('appointments')
        .select('*, clients(*)')
        .gte('starts_at', from.toUtc().toIso8601String())
        .lt('starts_at', to.toUtc().toIso8601String())
        .order('starts_at');
    return rows.map(Appointment.fromMap).toList();
  }

  Future<int?> _countExtras() async {
    try {
      final list = await loadExtrasOfMonth(DateTime.now());
      return list.where((e) => e.status == 'done').length;
    } catch (_) {
      return null; // ο πίνακας δεν υπάρχει ακόμα
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 36, 16, 40),
        children: [
          Text(
            formatDayTitle(now),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Text(
            currentUserName().isEmpty ? greetingNow() : '${greetingNow()}, ${currentUserName()}',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.8),
          ),
          const SizedBox(height: 28),

          // Βασικοί αριθμοί
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _clients,
            builder: (context, snap) {
              final rows = snap.data;
              final total = rows?.fold<num>(0, (s, r) => s + ((r['subscription'] as num?) ?? 0));
              return _KpiRow(
                children: [
                  _Kpi(
                    icon: Icons.people_outline,
                    label: 'Ενεργοί πελάτες',
                    value: rows == null ? (snap.hasError ? '—' : null) : '${rows.length}',
                  ),
                  _Kpi(
                    icon: Icons.euro,
                    label: 'Συνδρομές / μήνα',
                    value: total == null ? (snap.hasError ? '—' : null) : '€${_money(total)}',
                  ),
                  FutureBuilder<List<Appointment>>(
                    future: _today,
                    builder: (context, s) => _Kpi(
                      icon: Icons.event_outlined,
                      label: 'Ραντεβού σήμερα',
                      value: s.hasData ? '${s.data!.where((a) => a.isActive).length}' : (s.hasError ? '—' : null),
                    ),
                  ),
                  FutureBuilder<int?>(
                    future: _extrasDone,
                    builder: (context, s) => _Kpi(
                      icon: Icons.bolt_outlined,
                      label: 'Έξτρα αυτόν τον μήνα',
                      value: s.connectionState == ConnectionState.done ? '${s.data ?? '—'}' : null,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),

          LayoutBuilder(
            builder: (context, c) {
              final today = _TodayPanel(future: _today, onOpenCalendar: () => widget.onOpenSection(2));
              final quick = _QuickAccess(onOpen: widget.onOpenSection);
              if (c.maxWidth < 860) {
                return Column(children: [today, const SizedBox(height: 20), quick]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: today),
                  const SizedBox(width: 20),
                  Expanded(flex: 6, child: quick),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static String _money(num v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);
}

class _KpiRow extends StatelessWidget {
  const _KpiRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String? value; // null = φορτώνει

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textMuted),
                ),
              ),
              Icon(icon, size: 18, color: AppColors.textSubtle),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: value == null
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : Text(value!, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
          ),
        ],
      ),
    );
  }
}

/// Λευκό πλαίσιο με λεπτό περίγραμμα, η βάση όλων των καρτών εδώ.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle(this.title, {this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        ?action,
      ],
    );
  }
}

class _TodayPanel extends StatelessWidget {
  const _TodayPanel({required this.future, required this.onOpenCalendar});
  final Future<List<Appointment>> future;
  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelTitle(
            'Πρόγραμμα ημέρας',
            action: TextButton(onPressed: onOpenCalendar, child: const Text('Ημερολόγιο')),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Appointment>>(
            future: future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                );
              }
              if (snap.hasError) {
                return const _Muted('Δεν ήταν δυνατή η φόρτωση του προγράμματος.');
              }
              final list = snap.data!;
              if (list.isEmpty) return const _Muted('Δεν υπάρχουν ραντεβού για σήμερα.');
              return Column(
                children: [
                  for (var i = 0; i < list.length; i++) ...[if (i > 0) const Divider(), _AppointmentRow(appt: list[i])],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AppointmentRow extends StatelessWidget {
  const _AppointmentRow({required this.appt});
  final Appointment appt;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = appt.statusColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              formatTime(appt.startsAt),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Container(
            width: 3,
            height: 32,
            decoration: BoxDecoration(
              color: appt.client?.color ?? AppColors.green,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appt.client?.fullName ?? 'Πελάτης',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                if ((appt.job ?? '').isNotEmpty)
                  Text(
                    appt.job!,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
            child: Text(
              appt.statusLabel,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.textMuted),
      ),
    );
  }
}

class _QuickAccess extends StatelessWidget {
  const _QuickAccess({required this.onOpen});
  final ValueChanged<int> onOpen;

  static const _items = [
    (1, Icons.people_outline, 'Πελάτες', 'Στοιχεία και πληρωμές'),
    (2, Icons.calendar_month_outlined, 'Ημερολόγιο', 'Ραντεβού του μήνα'),
    (3, Icons.bolt_outlined, 'Έξτρα', 'Δουλειές μιας φοράς'),
    (4, Icons.park_outlined, 'Δέντρα & Φυτά', 'Οδηγός φροντίδας'),
    (5, Icons.science_outlined, 'Φάρμακα', 'Αρχείο φαρμάκων'),
    (6, Icons.handyman_outlined, 'Εργαλεία', 'Αρχείο εργαλείων'),
    (7, Icons.warehouse_outlined, 'Αποθήκες', 'Τι είναι πού'),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PanelTitle('Γρήγορη πρόσβαση'),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 320,
              mainAxisExtent: 76,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: _items.length,
            itemBuilder: (context, i) {
              final (section, icon, title, subtitle) = _items[i];
              return _QuickTile(icon: icon, title: title, subtitle: subtitle, onTap: () => onOpen(section));
            },
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: AppColors.surfaceMuted,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 20, color: AppColors.green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.textSubtle),
            ],
          ),
        ),
      ),
    );
  }
}
