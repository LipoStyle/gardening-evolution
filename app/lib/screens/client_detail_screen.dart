import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/client.dart';
import '../theme/app_theme.dart';
import 'calendar_screen.dart' show AppointmentFormScreen;
import 'client_form_screen.dart';
import 'garden_map_screen.dart';
import 'jobs_screen.dart';
import 'property_remedies_screen.dart';
import 'property_screens.dart';
import 'visit_log_screen.dart';
import 'payments_screen.dart';
import 'visits_screen.dart';

/// Όλα τα στοιχεία ενός πελάτη, από τους πίνακες client_*.
class _Details {
  _Details({
    required this.payments,
    required this.visits,
    required this.jobs,
    required this.remedies,
    required this.logs,
    required this.tools,
    required this.plants,
  });
  final List<Map<String, dynamic>> payments;
  final List<Map<String, dynamic>> visits;
  final List<Map<String, dynamic>> jobs;
  final List<Map<String, dynamic>> remedies;
  final List<Map<String, dynamic>> logs;
  final List<Map<String, dynamic>> tools;
  final List<Map<String, dynamic>> plants;
}

class ClientDetailScreen extends StatefulWidget {
  const ClientDetailScreen({super.key, required this.client});
  final Client client;

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  late Future<_Details> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Details> _load() async {
    final db = Supabase.instance.client;
    final id = widget.client.id;
    Future<List<Map<String, dynamic>>> rows(String table) =>
        db.from(table).select().eq('client_id', id).order('created_at', ascending: false);

    // Για πίνακες που ίσως δεν έχουν δημιουργηθεί ακόμα (004_client_tools_plants.sql):
    // αν λείπουν, η σελίδα συνεχίζει να δουλεύει με άδεια λίστα.
    Future<List<Map<String, dynamic>>> optionalRows(String table) async {
      try {
        return await db.from(table).select('id').eq('client_id', id);
      } catch (_) {
        return const [];
      }
    }

    final r = await Future.wait([
      rows('client_payments'),
      rows('client_visits'),
      rows('client_jobs'),
      rows('client_remedies'),
      rows('client_calendar_logs'),
      optionalRows('client_tools'),
      optionalRows('client_plants'),
    ]);
    return _Details(
      payments: r[0],
      visits: r[1],
      jobs: r[2],
      remedies: r[3],
      logs: r[4],
      tools: r[5],
      plants: r[6],
    );
  }

  // Ο πίνακας αποθηκεύει τον μήνα ως κείμενο. Δεχόμαστε τις πιο συνηθισμένες
  // μορφές (2026-11, 11/2026, November 2026, Νοέμβριος 2026 κ.λπ.).
  static const _en = ['january', 'february', 'march', 'april', 'may', 'june', 'july',
    'august', 'september', 'october', 'november', 'december'];
  static const _el = ['ιανουάριος', 'φεβρουάριος', 'μάρτιος', 'απρίλιος', 'μάιος', 'ιούνιος',
    'ιούλιος', 'αύγουστος', 'σεπτέμβριος', 'οκτώβριος', 'νοέμβριος', 'δεκέμβριος'];

  bool _isCurrentMonth(Object? value) {
    if (value == null) return false;
    final v = value.toString().trim().toLowerCase();
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month;
    final mm = m.toString().padLeft(2, '0');
    final exact = {'$y-$mm', '$y-$m', '$mm/$y', '$m/$y', '$mm-$y', '$y/$mm'};
    if (exact.contains(v)) return true;
    final hasName = v.contains(_en[m - 1]) || v.contains(_el[m - 1]);
    return hasName && (v.contains(y) || !RegExp(r'\d{4}').hasMatch(v));
  }

  Map<String, dynamic>? _currentRow(List<Map<String, dynamic>> rows) {
    for (final r in rows) {
      if (_isCurrentMonth(r['month'])) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.fullName, overflow: TextOverflow.ellipsis),
        shape: const Border(),
        actions: [
          IconButton(
            tooltip: 'Επεξεργασία πελάτη',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final changed = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => ClientFormScreen(client: c)),
              );
              // Γυρνάμε στη λίστα ώστε να φορτωθούν τα νέα στοιχεία.
              if (changed == true && context.mounted) Navigator.pop(context, true);
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<_Details>(
        future: _future,
        builder: (context, snap) {
          final d = snap.data;
          return RefreshIndicator(
            onRefresh: () async {
              final f = _load();
              setState(() { _future = f; });
              await f;
            },
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _Header(
                  client: c,
                  onCall: (c.mobile ?? '').trim().isEmpty ? null : _call,
                  onDirections: c.cityLabel.isEmpty ? null : _directions,
                  onAppointment: _newAppointment,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (snap.connectionState != ConnectionState.done)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (snap.hasError)
                        Text('Σφάλμα φόρτωσης: ${snap.error}',
                            style: const TextStyle(color: AppColors.danger))
                      else ...[
                        _stats(c, d!),
                        const SizedBox(height: 16),
                        _infoCard(c),
                        const SizedBox(height: 16),
                        _sections(d),
                        const SizedBox(height: 24),
                        OutlinedButton.icon(
                          onPressed: _deleting ? null : _deleteClient,
                          icon: _deleting
                              ? const SizedBox(
                                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.delete_outline),
                          label: const Text('Διαγραφή πελάτη'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: Color(0xFFF1C9C9)),
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  bool _deleting = false;

  /// Διαγράφει τον πελάτη μαζί με ό,τι είναι δεμένο πάνω του.
  /// Πρώτα τα δεμένα στοιχεία, μετά ο ίδιος ο πελάτης: αλλιώς η βάση
  /// αρνείται τη διαγραφή επειδή υπάρχουν εγγραφές που τον δείχνουν.
  Future<void> _deleteClient() async {
    final c = widget.client;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Διαγραφή ${c.fullName};'),
        content: const Text(
          'Θα σβηστούν μαζί και οι πληρωμές, οι επισκέψεις, οι εκκρεμείς δουλειές, '
          'τα φάρμακα, το ιστορικό και τα ραντεβού του πελάτη.\n\n'
          'Η διαγραφή δεν αναιρείται και ισχύει και για το site.',
        ),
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

    setState(() => _deleting = true);
    final db = Supabase.instance.client;
    try {
      for (final table in const [
        'client_payments',
        'client_visits',
        'client_jobs',
        'client_remedies',
        'client_calendar_logs',
        'appointments',
      ]) {
        await db.from(table).delete().eq('client_id', c.id);
      }
      await db.from('clients').delete().eq('id', c.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ο πελάτης ${c.fullName} διαγράφηκε')),
      );
      Navigator.pop(context, true); // η λίστα ανανεώνεται
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Σφάλμα διαγραφής: $e')));
    }
  }

  Future<void> _openPayments() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PaymentsScreen(client: widget.client)),
    );
    if (changed == true && mounted) {
      final f = _load();
      setState(() {
        _future = f;
      });
    }
  }

  // ---------------------------------------------------------- Κουμπιά κεφαλίδας

  Future<void> _launch(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Δεν βρέθηκε εφαρμογή για να ανοίξει')),
      );
    }
  }

  Future<void> _call() => _launch(Uri(scheme: 'tel', path: widget.client.mobile!.replaceAll(' ', '')));

  /// Ανοίγει τους χάρτες στην περιοχή του πελάτη.
  Future<void> _directions() => _launch(Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': widget.client.cityLabel,
      }));

  Future<void> _newAppointment() async {
    final now = DateTime.now();
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AppointmentFormScreen(
          date: DateTime(now.year, now.month, now.day),
          clientId: widget.client.id,
        ),
      ),
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Το ραντεβού μπήκε στο ημερολόγιο')),
      );
    }
  }

  /// Ανοίγει μια σελίδα και ξαναφορτώνει τα στοιχεία αν εκείνη επιστρέψει true.
  Future<void> _openPage(Widget page) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => page));
    if (changed == true && mounted) {
      final f = _load();
      setState(() {
        _future = f;
      });
    }
  }

  Future<void> _openRemedies() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PropertyRemediesScreen(client: widget.client)),
    );
    if (changed == true && mounted) {
      final f = _load();
      setState(() {
        _future = f;
      });
    }
  }

  Future<void> _openJobs() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => JobsScreen(client: widget.client)),
    );
    if (changed == true && mounted) {
      final f = _load();
      setState(() {
        _future = f;
      });
    }
  }

  Future<void> _openVisits() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VisitsScreen(client: widget.client)),
    );
    if (changed == true && mounted) {
      final f = _load();
      setState(() {
        _future = f;
      });
    }
  }

  Widget _stats(Client c, _Details d) {
    final pay = _currentRow(d.payments);
    final paid = pay?['paid'] == true;
    // Παλιότεροι μήνες που έμειναν απλήρωτοι.
    final olderUnpaid = d.payments
        .where((r) => r['paid'] != true && !_isCurrentMonth(r['month']))
        .length;
    final visit = _currentRow(d.visits);
    final done = (visit?['completed_dates'] as List?)?.length ?? 0;
    final max = c.maxVisits ?? 0;
    final progress = max == 0 ? 0.0 : (done / max).clamp(0.0, 1.0);

    return Row(
      children: [
        Expanded(
          child: _Box(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
              onTap: _openPayments,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text('Πληρωμή μήνα', style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                    ),
                    Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      pay == null ? Icons.remove : (paid ? Icons.check : Icons.close),
                      size: 18,
                      color: paid ? AppColors.green : AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      pay == null ? 'Χωρίς εγγραφή' : (paid ? 'Πληρώθηκε' : 'Απλήρωτο'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: pay == null
                            ? AppColors.textMuted
                            : (paid ? AppColors.green : AppColors.danger),
                      ),
                    ),
                  ],
                ),
                if (olderUnpaid > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    '+ $olderUnpaid ${olderUnpaid == 1 ? 'παλιός απλήρωτος' : 'παλιοί απλήρωτοι'}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.danger),
                  ),
                ],
              ],
            ),
              ),
            ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Box(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: _openVisits,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Επισκέψεις μήνα',
                                style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                          ),
                          Text('$done / $max',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: AppColors.border,
                          color: AppColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoCard(Client c) {
    Widget row(String label, String value, {bool last = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEEF0EB))),
          ),
          child: Row(
            children: [
              Text(label, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(value,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        );

    return _Box(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          row('Συνδρομή', c.subscriptionLabel),
          row('Επισκέψεις ανά μήνα', '${c.maxVisits ?? '—'}'),
          row('Προτιμώμενες μέρες',
              c.preferredDaysLabel),
          row('Κινητό', (c.mobile ?? '').isEmpty ? '—' : c.mobile!, last: true),
        ],
      ),
    );
  }

  Widget _sections(_Details d) {
    return _Box(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _Section(
            icon: Icons.task_alt,
            title: 'Εκκρεμείς δουλειές',
            count: d.jobs.length,
            empty: 'Καμία εκκρεμότητα',
            onTap: _openJobs,
          ),
          _Section(
            icon: Icons.science_outlined,
            title: 'Φάρμακα σπιτιού',
            count: d.remedies.length,
            empty: 'Κανένα φάρμακο',
            onTap: _openRemedies,
          ),
          _Section(
            icon: Icons.history,
            title: 'Ιστορικό επισκέψεων',
            count: d.logs.length,
            empty: '',
            onTap: () => _openPage(VisitLogScreen(client: widget.client)),
          ),
          _Section(
            icon: Icons.map_outlined,
            title: 'Χάρτης κήπου',
            empty: '',
            onTap: () => _openPage(GardenMapScreen(client: widget.client)),
          ),
          _Section(
            icon: Icons.park_outlined,
            title: 'Δέντρα & Φυτά σπιτιού',
            count: d.plants.length,
            empty: '',
            onTap: () => _openPage(propertyPlantsScreen(widget.client)),
          ),
          _Section(
            icon: Icons.handyman_outlined,
            title: 'Εργαλεία σπιτιού',
            count: d.tools.length,
            empty: '',
            onTap: () => _openPage(propertyToolsScreen(widget.client)),
          ),
          const _Section(
            icon: Icons.photo_camera_outlined,
            title: 'Φωτογραφίες & βίντεο',
            empty: 'Έρχεται σύντομα',
            disabled: true,
            last: true,
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.client,
    required this.onCall,
    required this.onDirections,
    required this.onAppointment,
  });
  final Client client;
  final VoidCallback? onCall; // null = δεν υπάρχει κινητό
  final VoidCallback? onDirections; // null = δεν υπάρχει πόλη
  final VoidCallback onAppointment;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      child: Column(
        children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: client.color,
            child: Text(
              client.initials,
              style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            client.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.place_outlined, size: 16, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Text(client.cityLabel.isEmpty ? '—' : client.cityLabel,
                  style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _ActionButton(icon: Icons.phone_outlined, label: 'Κλήση', onTap: onCall)),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(icon: Icons.navigation_outlined, label: 'Οδηγίες', onTap: onDirections),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                    icon: Icons.calendar_month_outlined, label: 'Ραντεβού', onTap: onAppointment),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Τα τρία πράσινα κουμπιά κάτω από το όνομα, όπως στο design.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = enabled ? AppColors.green : AppColors.textMuted;
    return Material(
      color: enabled ? AppColors.greenSoft : const Color(0xFFF1F3EE),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.empty,
    this.count,
    this.disabled = false,
    this.last = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String empty;
  final int? count;
  final bool disabled;
  final bool last;

  /// Αν δοθεί, η ενότητα ανοίγει δική της σελίδα αντί να αναπτύσσεται.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap != null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEEF0EB))),
        ),
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: AppColors.green),
          title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count != null) Text('$count', style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEEF0EB))),
      ),
      child: ExpansionTile(
        enabled: !disabled,
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(icon, color: disabled ? AppColors.textMuted : AppColors.green),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: disabled ? AppColors.textMuted : AppColors.text,
          ),
        ),
        subtitle: disabled
            ? Text(empty, style: const TextStyle(fontSize: 12, color: AppColors.textMuted))
            : null,
        trailing: disabled
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (count != null)
                    Text('$count', style: const TextStyle(color: AppColors.textMuted)),
                  const SizedBox(width: 6),
                  const Icon(Icons.expand_more, color: AppColors.textMuted),
                ],
              ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(empty, style: const TextStyle(color: AppColors.textMuted)),
          ),
        ],
      ),
    );
  }
}
