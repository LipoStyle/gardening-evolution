import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/extra_job.dart';
import '../theme/app_theme.dart';
import 'calendar_screen.dart';
import 'clients_screen.dart';
import 'extras_screen.dart';
import 'password_screen.dart';
import 'plants_screen.dart';
import 'remedies_screen.dart';
import 'storage_screen.dart';
import 'tools_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = Supabase.instance.client;
  late Future<int> _clientCount = _countClients();
  late Future<int?> _extrasDone = _countExtras();

  /// Πόσα έξτρα έγιναν αυτόν τον μήνα (null αν ο πίνακας δεν υπάρχει ακόμα).
  Future<int?> _countExtras() async {
    try {
      final list = await loadExtrasOfMonth(DateTime.now());
      return list.where((e) => e.status == 'done').length;
    } catch (_) {
      return null;
    }
  }

  Future<int> _countClients() => _db.from('clients').count(CountOption.exact);

  String get _greeting => DateTime.now().hour < 12 ? 'Καλημέρα,' : 'Καλησπέρα,';

  String get _displayName {
    final user = _db.auth.currentUser;
    final name = user?.userMetadata?['name'] as String?;
    if (name != null && name.isNotEmpty) return name;
    return user?.email?.split('@').first ?? '';
  }

  String get _initials {
    final parts = _displayName.trim().split(RegExp(r'\s+'));
    return parts.where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Μπάρα χρήστη
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.green,
                    child: Text(
                      _initials,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_greeting, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                        Text(
                          _displayName,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Αλλαγή κωδικού',
                    icon: const Icon(Icons.key_outlined),
                    onPressed: () => SetPasswordScreen.open(context),
                  ),
                  IconButton(
                    tooltip: 'Αποσύνδεση',
                    icon: const Icon(Icons.logout),
                    onPressed: () => _db.auth.signOut(),
                  ),
                ],
              ),
            ),

            // Καρτέλες
            Expanded(
              child: GridView.count(
                padding: const EdgeInsets.all(20),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.15,
                children: [
                  FutureBuilder<int>(
                    future: _clientCount,
                    builder: (context, snap) => _DashboardTile(
                      icon: Icons.people_outline,
                      title: 'Πελάτες',
                      subtitle: snap.hasData
                          ? '${snap.data} ενεργοί'
                          : (snap.hasError ? 'Σφάλμα φόρτωσης' : 'Φόρτωση…'),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClientsScreen()));
                        if (mounted) {
                          setState(() {
                            _clientCount = _countClients();
                          });
                        }
                      },
                    ),
                  ),
                  _DashboardTile(
                    icon: Icons.calendar_month_outlined,
                    title: 'Ημερολόγιο',
                    subtitle: 'Ραντεβού μήνα',
                    onTap: () => _open(const CalendarScreen()),
                  ),
                  FutureBuilder<int?>(
                    future: _extrasDone,
                    builder: (context, snap) => _DashboardTile(
                      icon: Icons.bolt_outlined,
                      title: 'Έξτρα',
                      subtitle: snap.data == null ? 'Πελάτες μιας φοράς' : '${snap.data} αυτόν τον μήνα',
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExtrasScreen()));
                        if (mounted) {
                          setState(() {
                            _extrasDone = _countExtras();
                          });
                        }
                      },
                    ),
                  ),
                  _DashboardTile(
                    icon: Icons.handyman_outlined,
                    title: 'Εργαλεία',
                    subtitle: 'Αρχείο εργαλείων',
                    onTap: () => _open(const ToolsScreen()),
                  ),
                  _DashboardTile(
                    icon: Icons.park_outlined,
                    title: 'Δέντρα & Φυτά',
                    subtitle: 'Οδηγός φροντίδας',
                    onTap: () => _open(const PlantsScreen()),
                  ),
                  _DashboardTile(
                    icon: Icons.science_outlined,
                    title: 'Φάρμακα',
                    subtitle: 'Αρχείο φαρμάκων',
                    onTap: () => _open(const RemediesScreen()),
                  ),
                  _DashboardTile(
                    icon: Icons.warehouse_outlined,
                    title: 'Αποθήκες',
                    subtitle: 'Τι είναι πού',
                    onTap: () => _open(const StorageScreen()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardTile extends StatelessWidget {
  const _DashboardTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.greenSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.green),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
