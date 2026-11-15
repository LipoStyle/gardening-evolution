import 'package:flutter/material.dart';

import '../models/client.dart' show normalizeGreek;
import '../widgets/common.dart';

/// Κοινή οθόνη λίστας για Εργαλεία, Φάρμακα και Δέντρα & Φυτά:
/// αναζήτηση, φίλτρα, λίστα από κάρτες και κουμπί «+».
class EntityListScreen<T> extends StatefulWidget {
  const EntityListScreen({
    super.key,
    required this.title,
    required this.addTooltip,
    required this.searchHint,
    required this.emptyText,
    required this.load,
    required this.searchText,
    required this.filters,
    required this.matchesFilter,
    required this.itemBuilder,
    required this.openForm,
  });

  final String title;
  final String addTooltip;
  final String searchHint;
  final String emptyText;
  final Future<List<T>> Function() load;
  final String Function(T item) searchText;
  final List<(String?, String)> filters;
  final bool Function(T item, String filterKey) matchesFilter;
  final Widget Function(BuildContext context, T item, VoidCallback onTap) itemBuilder;

  /// Ανοίγει τη φόρμα (item == null για νέο). Επιστρέφει true αν άλλαξε κάτι.
  final Future<bool?> Function(BuildContext context, T? item) openForm;

  @override
  State<EntityListScreen<T>> createState() => _EntityListScreenState<T>();
}

class _EntityListScreenState<T> extends State<EntityListScreen<T>> {
  late Future<List<T>> _future = widget.load();
  String _query = '';
  String? _filter;

  Future<void> _reload() async {
    final f = widget.load();
    setState(() { _future = f; });
    await f;
  }

  Future<void> _open(T? item) async {
    final changed = await widget.openForm(context, item);
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [AddAction(tooltip: widget.addTooltip, onPressed: () => _open(null))],
      ),
      body: FutureBuilder<List<T>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);

          final all = snap.data!;
          final q = normalizeGreek(_query);
          final shown = all.where((it) {
            final okQuery = q.isEmpty || normalizeGreek(widget.searchText(it)).contains(q);
            final okFilter = _filter == null || widget.matchesFilter(it, _filter!);
            return okQuery && okFilter;
          }).toList();

          final options = <(String?, String)>[
            (null, 'Όλα · ${all.length}'),
            ...widget.filters,
          ];

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                SearchField(hint: widget.searchHint, onChanged: (v) => setState(() => _query = v)),
                const SizedBox(height: 12),
                FilterRow(options: options, selected: _filter, onSelected: (k) => setState(() => _filter = k)),
                const SizedBox(height: 14),
                if (all.isEmpty)
                  EmptyState(widget.emptyText)
                else if (shown.isEmpty)
                  const EmptyState('Δεν βρέθηκε τίποτα')
                else
                  for (final it in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: widget.itemBuilder(context, it, () => _open(it)),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
