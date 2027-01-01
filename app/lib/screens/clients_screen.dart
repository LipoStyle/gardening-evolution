import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/client.dart';
import '../services/urgency.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart' show AddAction;
import '../widgets/smoke_glow.dart';
import 'client_detail_screen.dart';
import 'client_form_screen.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  late Future<List<Client>> _future;
  Map<String, Urgency>? _urgencies; // null = δεν ξέρουμε (ακόμα), άρα χωρίς χρώμα
  String _query = '';
  String? _city; // κλειδί πόλης (cityKey), null = όλες οι περιοχές

  @override
  void initState() {
    super.initState();
    _future = _load();
    _loadUrgencies();
  }

  /// Τα χρώματα φορτώνουν ξεχωριστά: αν αποτύχουν, η λίστα ανοίγει κανονικά
  /// χωρίς φωτισμό, αντί να δείχνει πράσινο χωρίς να το ξέρουμε.
  Future<void> _loadUrgencies() async {
    Map<String, Urgency>? result;
    try {
      result = await loadUrgencies();
    } catch (_) {}
    if (mounted) setState(() => _urgencies = result);
  }

  Future<List<Client>> _load() async {
    final rows = await Supabase.instance.client.from('clients').select().order('name');
    return rows.map(Client.fromMap).toList();
  }

  /// Ανοίγει μια σελίδα και ανανεώνει τη λίστα αν εκείνη επιστρέψει true.
  Future<void> _openPage(Widget page) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    if (changed == true) {
      _refresh();
    } else {
      _loadUrgencies(); // μπορεί να γράφτηκε επίσκεψη στη σελίδα του πελάτη
    }
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() { _future = f; });
    _loadUrgencies();
    await f;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Πελάτες'),
        actions: [AddAction(tooltip: 'Νέος πελάτης', onPressed: () => _openPage(const ClientFormScreen()))],
      ),
      body: FutureBuilder<List<Client>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _ErrorView(message: '${snap.error}', onRetry: _refresh);
          }
          final all = snap.data!;
          final total = all.fold<num>(0, (s, c) => s + (c.subscription ?? 0));
          // Ομαδοποίηση πόλεων: ίδιο κλειδί = ένα φίλτρο. Ως όνομα δείχνουμε
          // τη γραφή που εμφανίζεται πιο συχνά.
          final variants = <String, Map<String, int>>{};
          for (final c in all) {
            if (c.cityKey.isEmpty) continue;
            final m = variants.putIfAbsent(c.cityKey, () => {});
            m[c.cityLabel] = (m[c.cityLabel] ?? 0) + 1;
          }
          final cities = variants.entries.map((e) {
            final label = e.value.entries.reduce((a, b) => b.value > a.value ? b : a).key;
            return (key: e.key, label: label);
          }).toList()
            ..sort((a, b) => a.label.compareTo(b.label));

          final q = normalizeGreek(_query);
          final shown = all.where((c) {
            final matchesQuery = q.isEmpty ||
                normalizeGreek(c.fullName).contains(q) ||
                c.cityKey.contains(q);
            final matchesCity = _city == null || c.cityKey == _city;
            return matchesQuery && matchesCity;
          }).toList();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _StatTile(label: 'Σύνολο πελατών', value: '${all.length}')),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatTile(
                              label: 'Συνδρομές / μήνα',
                              value: '€${total.toStringAsFixed(total == total.roundToDouble() ? 0 : 2)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: const InputDecoration(
                          hintText: 'Αναζήτηση πελάτη',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _CityChip(
                              label: 'Όλοι',
                              selected: _city == null,
                              onTap: () => setState(() => _city = null),
                            ),
                            for (final c in cities)
                              _CityChip(
                                label: c.label,
                                selected: _city == c.key,
                                onTap: () => setState(() => _city = c.key),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (shown.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text('Δεν βρέθηκαν πελάτες', style: TextStyle(color: AppColors.textMuted)),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    sliver: SliverGrid.builder(
                      // Στο κινητό 2 στήλες, σε μεγάλη οθόνη όσες χωράνε.
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 260,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 188,
                      ),
                      itemCount: shown.length,
                      itemBuilder: (context, i) => ClientCard(
                        client: shown[i],
                        urgency: _urgencies == null ? null : _urgencies![shown[i].id] ?? Urgency.ok,
                        onTap: () => _openPage(ClientDetailScreen(client: shown[i])),
                      ),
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

class ClientCard extends StatelessWidget {
  const ClientCard({super.key, required this.client, required this.urgency, required this.onTap});
  final Client client;

  /// null = άγνωστο, η κάρτα μένει χωρίς φωτισμό.
  final Urgency? urgency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (glow, status) = switch (urgency) {
      Urgency.ok => (const Color(0xFF22A34A), 'Όλα εντάξει'),
      Urgency.postponed => (const Color(0xFFF97316), 'Έχει αναβολή'),
      Urgency.urgent => (const Color(0xFFDC2626), 'Επείγει'),
      null => (null, null),
    };
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SmokeGlow(
        color: glow,
        seed: client.id.hashCode,
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            label: status,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: client.color,
                    child: Text(
                      client.initials,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Το κείμενο παίρνει όσο χώρο περισσεύει και κόβεται με «…»
                  // αντί να ξεχειλίζει, όποιο κι αν είναι το μέγεθος γραμματοσειράς.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            client.fullName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.place_outlined, size: 14, color: AppColors.textMuted),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                client.cityLabel.isEmpty ? '—' : client.cityLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      client.subscriptionLabel,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.green),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _CityChip extends StatelessWidget {
  const _CityChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: AppColors.green,
        backgroundColor: AppColors.surface,
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF3E453C),
          fontWeight: FontWeight.w500,
        ),
        side: BorderSide(color: selected ? AppColors.green : AppColors.inputBorder),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Δεν ήταν δυνατή η φόρτωση', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Δοκίμασε ξανά')),
          ],
        ),
      ),
    );
  }
}
