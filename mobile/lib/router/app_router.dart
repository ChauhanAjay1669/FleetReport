import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/trip.dart';
import '../providers/auth_provider.dart';
import '../screens/admin/admin_shell.dart';
import '../screens/attendance_calendar_screen.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/pending_approval_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/trip_details_screen.dart';
import '../screens/vehicle_entry_screen.dart';
import '../screens/vehicle_exit_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, __) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final authStatus = authState.status;
      final location = state.matchedLocation;

      if (authStatus == AuthStatus.unknown) {
        return location == '/splash' ? null : '/splash';
      }
      if (authStatus == AuthStatus.unauthenticated) {
        return location == '/login' ? null : '/login';
      }
      if (authStatus == AuthStatus.pendingApproval) {
        return location == '/pending' ? null : '/pending';
      }

      final isAdmin = authState.driver?.isAdmin ?? false;
      if (authStatus == AuthStatus.authenticated) {
        if (location == '/splash' ||
            location == '/login' ||
            location == '/pending') {
          return isAdmin ? '/admin' : '/home';
        }
        if (location.startsWith('/admin') && !isAdmin) {
          return '/home';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/pending',
        builder: (_, __) => const PendingApprovalScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, __) => const AdminShell(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, __) => const HomeScreen(),
      ),
      GoRoute(
        path: '/attendance',
        builder: (_, __) => const AttendanceCalendarScreen(),
      ),
      GoRoute(
        path: '/exit',
        builder: (_, __) => const VehicleExitScreen(),
      ),
      GoRoute(
        path: '/entry',
        builder: (_, __) => const VehicleEntryScreen(),
      ),
      GoRoute(
        path: '/trip/:id',
        builder: (_, state) {
          final tripId = state.pathParameters['id']!;
          final extraTrip = state.extra is Trip ? state.extra as Trip : null;
          return TripDetailsScreen(tripId: tripId, initialTrip: extraTrip);
        },
      ),
    ],
  );
});
