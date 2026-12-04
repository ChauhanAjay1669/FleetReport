import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import 'admin_drivers_screen.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _selectedIndex = 0;
  int _pendingDriversCount = 0;

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(authProvider).driver;

    final pages = [
      AdminDriversScreen(
        onPendingCountChanged: (count) {
          if (mounted && count != _pendingDriversCount) {
            setState(() => _pendingDriversCount = count);
          }
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('FleetReport Admin • ${admin?.driverId ?? ''}'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _pendingDriversCount > 0,
              label: Text('$_pendingDriversCount'),
              child: const Icon(Icons.people_outline_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: _pendingDriversCount > 0,
              label: Text('$_pendingDriversCount'),
              child: const Icon(Icons.people_rounded),
            ),
            label: 'Drivers',
          ),
        ],
      ),
    );
  }
}
