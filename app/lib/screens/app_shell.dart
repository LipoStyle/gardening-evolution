import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../utils/user.dart';
import '../widgets/layout.dart';
import 'calendar_screen.dart';
import 'clients_screen.dart';
import 'dashboard_screen.dart';
import 'extras_screen.dart';
import 'home_screen.dart';
import 'password_screen.dart';
import 'plants_screen.dart';
import 'remedies_screen.dart';
import 'storage_screen.dart';
import 'tools_screen.dart';

/// Η κύρια οθόνη μετά τη σύνδεση.
/// Στο κινητό: η γνωστή Αρχική με τις καρτέλες.
/// Σε μεγάλη οθόνη: πλαϊνό μενού αριστερά και περιεχόμενο δεξιά.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    return isWideLayout(context) ? const DesktopShell() : const HomeScreen();
  }
}

class _Section {
  const _Section(this.label, this.icon, this.selectedIcon, this.builder);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final WidgetBuilder builder;
}

class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key});

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  int _index = 0;
  var _navKey = GlobalKey<NavigatorState>();

  late final List<_Section> _sections = [
    _Section(
      'Επισκόπηση',
      Icons.space_dashboard_outlined,
      Icons.space_dashboard,
      (_) => DashboardScreen(onOpenSection: _select),
    ),
    _Section('Πελάτες', Icons.people_outline, Icons.people, (_) => const ClientsScreen()),
    _Section('Ημερολόγιο', Icons.calendar_month_outlined, Icons.calendar_month, (_) => const CalendarScreen()),
    _Section('Έξτρα', Icons.bolt_outlined, Icons.bolt, (_) => const ExtrasScreen()),
    _Section('Δέντρα & Φυτά', Icons.park_outlined, Icons.park, (_) => const PlantsScreen()),
    _Section('Φάρμακα', Icons.science_outlined, Icons.science, (_) => const RemediesScreen()),
    _Section('Εργαλεία', Icons.handyman_outlined, Icons.handyman, (_) => const ToolsScreen()),
    _Section('Αποθήκες', Icons.warehouse_outlined, Icons.warehouse, (_) => const StorageScreen()),
  ];

  /// Ανοίγει μια ενότητα από την αρχή της. Ξαναπάτημα στην ίδια ενότητα
  /// γυρνάει στην πρώτη της σελίδα.
  void _select(int i) {
    setState(() {
      _index = i;
      _navKey = GlobalKey<NavigatorState>();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Sidebar(sections: _sections, selected: _index, onSelect: _select),
          Expanded(
            child: ColoredBox(
              color: AppColors.background,
              child: Theme(
                data: AppTheme.wideContent(theme),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      // Κάθε ενότητα έχει τη δική της πλοήγηση, ώστε οι
                      // υποσελίδες να ανοίγουν δεξιά και το μενού να μένει.
                      child: NavigatorPopHandler(
                        onPopWithResult: (_) => _navKey.currentState?.maybePop(),
                        child: Navigator(
                          key: _navKey,
                          onGenerateRoute: (settings) =>
                              MaterialPageRoute(settings: settings, builder: _sections[_index].builder),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.sections, required this.selected, required this.onSelect});
  final List<_Section> sections;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final name = currentUserName();
    final email = currentUserEmail();
    return Container(
      width: 264,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Λογότυπο
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.eco_outlined, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gardening Evolution',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2),
                        ),
                        SizedBox(height: 1),
                        Text('Διαχείριση εργασιών', style: TextStyle(fontSize: 12, color: AppColors.textSubtle)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'ΜΕΝΟΥ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: AppColors.textSubtle,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < sections.length; i++)
                    _NavItem(section: sections[i], selected: i == selected, onTap: () => onSelect(i)),
                ],
              ),
            ),
            const Divider(),
            // Χρήστης και αποσύνδεση
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.greenSoft,
                    child: Text(
                      initialsOf(name),
                      style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        if (email != null)
                          Text(
                            email,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSubtle),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Αλλαγή κωδικού',
                    icon: const Icon(Icons.key_outlined, size: 20, color: AppColors.textMuted),
                    onPressed: () => SetPasswordScreen.open(context),
                  ),
                  IconButton(
                    tooltip: 'Αποσύνδεση',
                    icon: const Icon(Icons.logout, size: 20, color: AppColors.textMuted),
                    onPressed: () => Supabase.instance.client.auth.signOut(),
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

class _NavItem extends StatelessWidget {
  const _NavItem({required this.section, required this.selected, required this.onTap});
  final _Section section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.green : AppColors.textMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? AppColors.greenSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          hoverColor: AppColors.surfaceMuted,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(selected ? section.selectedIcon : section.icon, size: 20, color: color),
                const SizedBox(width: 12),
                Text(
                  section.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? AppColors.green : AppColors.text,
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
