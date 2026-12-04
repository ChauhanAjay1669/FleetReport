import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../models/attendance.dart';
import '../models/trip.dart';
import '../providers/attendance_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/trip_provider.dart';
import '../widgets/info_row.dart';
import '../widgets/status_badge.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(tripProvider.notifier).loadDashboard();
        ref.read(attendanceProvider.notifier).loadToday();
      }
    });
  }

  Future<void> _showAddStopDialog(Trip activeTrip) async {
    final controller = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Destination Stop'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Next City / Stop',
            hintText: 'e.g. Vadodara Depot',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) Navigator.of(ctx).pop(text);
            },
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(90, 42),
            ),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (added != null && mounted) {
      await ref.read(tripProvider.notifier).addDestination(
            tripId: activeTrip.id,
            destination: added,
          );
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content:
            const Text('Are you sure you want to sign out of FleetReport?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(100, 42),
              backgroundColor: AppColors.primaryNavy,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final driver = ref.watch(authProvider).driver;
    final tripState = ref.watch(tripProvider);
    final attendanceState = ref.watch(attendanceProvider);
    final activeTrip = tripState.activeTrip;
    final recentTrip = tripState.recentTrip;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              ref.read(tripProvider.notifier).loadDashboard(),
              ref.read(attendanceProvider.notifier).loadToday(),
            ]);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 16, 22),
                  decoration: const BoxDecoration(
                    color: AppColors.primaryNavy,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(24),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryNavy,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.local_shipping_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'FleetReport',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          PopupMenuButton<String>(
                            icon: const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.secondaryNavy,
                              child: Icon(
                                Icons.person_outline_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            onSelected: (value) {
                              if (value == 'logout') {
                                _confirmLogout();
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem<String>(
                                enabled: false,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      driver?.name ?? 'Driver',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryText,
                                      ),
                                    ),
                                    Text(
                                      'ID: ${driver?.driverId ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.secondaryText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(),
                              const PopupMenuItem<String>(
                                value: 'logout',
                                child: Row(
                                  children: [
                                    Icon(Icons.logout_rounded,
                                        size: 18, color: AppColors.error),
                                    SizedBox(width: 10),
                                    Text(
                                      'Sign Out',
                                      style: TextStyle(color: AppColors.error),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Welcome, ${driver?.name ?? 'Driver'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Driver ID: ${driver?.driverId ?? '—'}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _AttendanceCard(
                      attendanceState: attendanceState,
                      hasActiveTrip: activeTrip != null,
                      onCheckIn: () =>
                          ref.read(attendanceProvider.notifier).checkIn(),
                      onCheckOut: () =>
                          ref.read(attendanceProvider.notifier).checkOut(),
                      onOpenCalendar: () => context.push('/attendance'),
                    ),
                    const SizedBox(height: 14),
                    if (tripState.errorMessage != null) ...[
                      _ErrorBanner(
                        message: tripState.errorMessage!,
                        onRetry: () =>
                            ref.read(tripProvider.notifier).loadDashboard(),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (tripState.isLoading &&
                        activeTrip == null &&
                        recentTrip == null)
                      const _LoadingCard()
                    else if (activeTrip != null)
                      _ActiveTripCard(
                        trip: activeTrip,
                        onAddStop: () => _showAddStopDialog(activeTrip),
                        onVehicleEntry: () => context.push('/entry'),
                        onViewDetails: () => context
                            .push('/trip/${activeTrip.id}', extra: activeTrip),
                      )
                    else
                      _ReadyEmptyCard(
                        onVehicleExit: () => context.push('/exit'),
                      ),
                    const SizedBox(height: 16),
                    if (tripState.completedTripsCount > 0) ...[
                      _SummaryRow(
                        completedTrips: tripState.completedTripsCount,
                        totalDistanceKm: tripState.totalDistanceKm,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (tripState.tripHistory
                        .where((t) => t.isCompleted)
                        .isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'Trip History',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                      ...tripState.tripHistory
                          .where((t) => t.isCompleted)
                          .take(5)
                          .map(
                            (trip) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _RecentTripCard(
                                trip: trip,
                                onTap: () => context.push('/trip/${trip.id}',
                                    extra: trip),
                              ),
                            ),
                          ),
                    ] else if (recentTrip != null) ...[
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'Recent Completed Trip',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                      _RecentTripCard(
                        trip: recentTrip,
                        onTap: () => context.push('/trip/${recentTrip.id}',
                            extra: recentTrip),
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.error, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Column(
          children: [
            CircularProgressIndicator(strokeWidth: 2.6),
            SizedBox(height: 14),
            Text(
              'Checking trip status...',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadyEmptyCard extends StatelessWidget {
  const _ReadyEmptyCard({required this.onVehicleExit});

  final VoidCallback onVehicleExit;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.success,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ready for Dispatch',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'No active trip in progress',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Select an available company vehicle, enter your destination, and capture the exit meter photo to start a trip.',
              style: TextStyle(fontSize: 13.5, color: AppColors.secondaryText),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onVehicleExit,
              icon: const Icon(Icons.departure_board_rounded, size: 20),
              label: const Text('Start Vehicle Exit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveTripCard extends StatelessWidget {
  const _ActiveTripCard({
    required this.trip,
    required this.onAddStop,
    required this.onVehicleEntry,
    required this.onViewDetails,
  });

  final Trip trip;
  final VoidCallback onAddStop;
  final VoidCallback onVehicleEntry;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Active Trip',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
                StatusBadge(status: trip.status),
              ],
            ),
            const Divider(height: 22),
            InfoRow(
              icon: Icons.directions_car_outlined,
              label: 'Vehicle',
              value: '${trip.vehicleRegistration} • ${trip.vehicleName}',
            ),
            InfoRow(
              icon: Icons.place_outlined,
              label: 'Route',
              value: trip.routeStops.join(' -> '),
            ),
            InfoRow(
              icon: Icons.schedule_rounded,
              label: 'Company Departure',
              value: IstDateFormatter.formatDateTime(trip.exitAt),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onAddStop,
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: const Text('Add Destination Stop'),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: onVehicleEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
              ),
              icon: const Icon(Icons.assignment_turned_in_rounded, size: 20),
              label: const Text('Submit Vehicle Entry'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onViewDetails,
              child: const Text('View Trip Details'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({
    required this.attendanceState,
    required this.hasActiveTrip,
    required this.onCheckIn,
    required this.onCheckOut,
    required this.onOpenCalendar,
  });

  final AttendanceState attendanceState;
  final bool hasActiveTrip;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;
  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    final AttendanceRecord? record = attendanceState.todayRecord;
    final status = record?.status ?? 'NOT_CHECKED_IN';
    final checkedIn = record?.isPresent ?? false;
    final checkedOut = record?.hasCheckedOut ?? false;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Today\'s Attendance',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
                TextButton.icon(
                  onPressed: onOpenCalendar,
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: const Text('Calendar'),
                ),
              ],
            ),
            Text(
              'Status: $status${record?.checkInAt != null ? ' • In: ${IstDateFormatter.formatCompact(record!.checkInAt)}' : ''}${record?.checkOutAt != null ? ' • Out: ${IstDateFormatter.formatCompact(record!.checkOutAt)}' : ''}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.secondaryText,
              ),
            ),
            if (attendanceState.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                attendanceState.errorMessage!,
                style: const TextStyle(fontSize: 12.5, color: AppColors.error),
              ),
            ],
            const SizedBox(height: 12),
            if (!checkedIn)
              ElevatedButton.icon(
                onPressed: attendanceState.isSubmitting ? null : onCheckIn,
                icon: const Icon(Icons.how_to_reg_rounded, size: 20),
                label: Text(
                  attendanceState.isSubmitting
                      ? 'Checking In...'
                      : 'Check In (Mark Present)',
                ),
              )
            else if (!checkedOut)
              OutlinedButton.icon(
                onPressed: attendanceState.isSubmitting || hasActiveTrip
                    ? null
                    : onCheckOut,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(
                  hasActiveTrip
                      ? 'Complete Active Trip Before Check-Out'
                      : 'Check Out',
                ),
              )
            else
              const Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'Attendance completed for today',
                    style: TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.completedTrips,
    required this.totalDistanceKm,
  });

  final int completedTrips;
  final double totalDistanceKm;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Completed Trips',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$completedTrips',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryNavy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Distance',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${totalDistanceKm.toStringAsFixed(1)} km',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryNavy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentTripCard extends StatelessWidget {
  const _RecentTripCard({required this.trip, required this.onTap});

  final Trip trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryNavy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.primaryNavy,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${trip.vehicleRegistration} → ${trip.destination}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: AppColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Completed ${IstDateFormatter.formatCompact(trip.entryAt)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.secondaryText),
            ],
          ),
        ),
      ),
    );
  }
}
