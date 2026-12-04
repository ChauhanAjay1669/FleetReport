import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import 'admin_attendance_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_drivers_availability_screen.dart';
import 'admin_drivers_screen.dart';
import 'admin_trips_screen.dart';
import 'admin_vehicles_screen.dart';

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
      const AdminDashboardScreen(),
      const AdminVehiclesScreen(),
      const AdminDriversAvailabilityScreen(),
      const AdminAttendanceScreen(),
      const AdminTripsScreen(),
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
        title: Text('Admin • ${admin?.driverId ?? ''}'),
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
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car_rounded),
            label: 'Vehicles',
          ),
          const NavigationDestination(
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge_rounded),
            label: 'Status',
          ),
          const NavigationDestination(
            icon: Icon(Icons.how_to_reg_outlined),
            selectedIcon: Icon(Icons.how_to_reg_rounded),
            label: 'Attend',
          ),
          const NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route_rounded),
            label: 'Trips',
          ),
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
