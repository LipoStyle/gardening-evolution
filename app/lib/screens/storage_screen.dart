import 'package:flutter/material.dart';

import '../models/inventory.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'remedies_screen.dart';
import 'tools_screen.dart';

class _Data {
  _Data(this.storages, this.tools, this.remedies);
  final List<Storage> storages;
  final List<Tool> tools;
  final List<Remedy> remedies;
}

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  late Future<_Data> _future = _load();
  String? _open; // id ανοιχτής αποθήκης ('' = «Χωρίς αποθήκη»)

  Future<_Data> _load() async {
    final storagesF = db.from('storages').select().order('name');
    final toolsF = loadTools();
    final remediesF = loadRemedies();
    final storages = (await storagesF).map(Storage.fromMap).toList();
    return _Data(storages, await toolsF, await remediesF);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() { _future = f; });
    await f;
  }

  Future<String?> _askName({String? initial}) => showTextDialog(
        context,
        title: initial == null ? 'Νέα αποθήκη' : 'Μετονομασία',
        initial: initial,
        hint: 'π.χ. Βαν, Αποθήκη σπιτιού',
      );

  Future<void> _add() async {
    final name = await _askName();
    if (name == null || name.trim().isEmpty) return;
    try {
      await db.from('storages').insert({'name': name.trim()});
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _rename(Storage s) async {
    final name = await _askName(initial: s.name);
    if (name == null || name.trim().isEmpty) return;
    try {
      await db.from('storages').update({'name': name.trim()}).eq('id', s.id!);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete(Storage s) async {
    if (!await confirmDelete(context, 'αποθήκης «${s.name}»')) return;
    try {
      // Τα αντικείμενα δεν σβήνονται: απλώς μένουν «Χωρίς αποθήκη».
      await db.from('storages').delete().eq('id', s.id!);
      _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _openItem(Widget form) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => form));
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Αποθήκες'),
        actions: [AddAction(tooltip: 'Νέα αποθήκη', onPressed: _add)],
      ),
      body: FutureBuilder<_Data>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return ErrorView(error: snap.error, onRetry: _reload);
          final d = snap.data!;

          final groups = <(Storage?, List<Tool>, List<Remedy>)>[
            for (final s in d.storages)
              (
                s,
                d.tools.where((t) => t.storageId == s.id).toList(),
                d.remedies.where((r) => r.storageId == s.id).toList(),
              ),
          ];
          final looseTools = d.tools.where((t) => t.storageId == null).toList();
          final looseRemedies = d.remedies.where((r) => r.storageId == null).toList();
          if (looseTools.isNotEmpty || looseRemedies.isNotEmpty) {
            groups.add((null, looseTools, looseRemedies));
          }

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (groups.isEmpty)
                  const EmptyState('Δεν έχεις φτιάξει ακόμα αποθήκες.\nΠάτα το + για να βάλεις την πρώτη, π.χ. «Βαν».')
                else
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                    child: Text('Πάτα μια αποθήκη για να δεις τι έχει μέσα.',
                        style: TextStyle(color: AppColors.textMuted)),
                  ),
                for (final (s, tools, remedies) in groups)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _StorageCard(
                      storage: s,
                      tools: tools,
                      remedies: remedies,
                      open: _open == (s?.id ?? ''),
                      onToggle: () => setState(() {
                        final key = s?.id ?? '';
                        _open = _open == key ? null : key;
                      }),
                      onRename: s == null ? null : () => _rename(s),
                      onDelete: s == null ? null : () => _delete(s),
                      onTool: (t) => _openItem(ToolFormScreen(tool: t)),
                      onRemedy: (r) => _openItem(RemedyFormScreen(remedy: r)),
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

class _StorageCard extends StatelessWidget {
  const _StorageCard({
    required this.storage,
    required this.tools,
    required this.remedies,
    required this.open,
    required this.onToggle,
    required this.onRename,
    required this.onDelete,
    required this.onTool,
    required this.onRemedy,
  });

  final Storage? storage;
  final List<Tool> tools;
  final List<Remedy> remedies;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final ValueChanged<Tool> onTool;
  final ValueChanged<Remedy> onRemedy;

  String get _summary {
    final t = tools.length, r = remedies.length;
    return '$t ${t == 1 ? 'εργαλείο' : 'εργαλεία'} · $r ${r == 1 ? 'φάρμακο' : 'φάρμακα'}';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: storage == null ? const Color(0xFFEEF2EC) : AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      storage == null ? Icons.help_outline : Icons.warehouse_outlined,
                      color: storage == null ? AppColors.textMuted : AppColors.green,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(storage?.name ?? 'Χωρίς αποθήκη',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 3),
                        Text(_summary, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  if (storage != null)
                    PopupMenuButton<String>(
                      tooltip: 'Επιλογές',
                      onSelected: (v) {
                        if (v == 'rename') {
                          onRename?.call();
                        } else {
                          onDelete?.call();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Μετονομασία')),
                        PopupMenuItem(value: 'delete', child: Text('Διαγραφή')),
                      ],
                    ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(Icons.expand_more, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEF0EB)))),
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: tools.isEmpty && remedies.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Άδεια αποθήκη. Όρισε αυτή την αποθήκη μέσα από ένα εργαλείο ή φάρμακο.',
                          style: TextStyle(color: AppColors.textMuted)),
                    )
                  : Column(
                      children: [
                        for (final t in tools)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.handyman_outlined, size: 20),
                            title: Text(t.name, style: const TextStyle(fontSize: 15)),
                            trailing: const Text('Εργαλείο',
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            onTap: () => onTool(t),
                          ),
                        for (final r in remedies)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.science_outlined, size: 20),
                            title: Text(r.name, style: const TextStyle(fontSize: 15)),
                            trailing: const Text('Φάρμακο',
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            onTap: () => onRemedy(r),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
