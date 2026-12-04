import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/report_formatter.dart';
import '../models/trip.dart';
import '../providers/trip_provider.dart';
import '../widgets/info_row.dart';
import '../widgets/status_badge.dart';

class TripDetailsScreen extends ConsumerStatefulWidget {
  const TripDetailsScreen({
    super.key,
    required this.tripId,
    this.initialTrip,
  });

  final String tripId;
  final Trip? initialTrip;

  @override
  ConsumerState<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends ConsumerState<TripDetailsScreen> {
  Trip? _trip;
  bool _isLoading = false;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _trip = widget.initialTrip;
    if (_trip == null) {
      _loadTrip();
    }
  }

  Future<void> _loadTrip() async {
    setState(() => _isLoading = true);
    final fetched =
        await ref.read(tripProvider.notifier).fetchTripById(widget.tripId);
    if (mounted) {
      setState(() {
        _trip = fetched;
        _isLoading = false;
      });
    }
  }

  Future<void> _shareReport(Trip trip) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    final reportText = TripReportFormatter.formatForShare(trip);

    try {
      final photoUrl =
          (trip.entryPhotoUrl != null && trip.entryPhotoUrl!.isNotEmpty)
              ? trip.entryPhotoUrl!
              : trip.exitPhotoUrl;

      XFile? photoXFile;
      if (photoUrl.isNotEmpty) {
        try {
          final tempDir = await getTemporaryDirectory();
          final filePath = '${tempDir.path}/fleetreport_${trip.id}.jpg';
          await Dio().download(photoUrl, filePath);
          if (File(filePath).existsSync()) {
            photoXFile = XFile(filePath);
          }
        } catch (_) {
          // If image download fails, fall back cleanly to text-only share.
        }
      }

      if (photoXFile != null) {
        await Share.shareXFiles(
          [photoXFile],
          text: reportText,
          subject: 'FleetReport — ${trip.vehicleRegistration}',
        );
      } else {
        await Share.share(
          reportText,
          subject: 'FleetReport — ${trip.vehicleRegistration}',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to open Share Sheet. Your trip is safely saved.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = _trip;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip Report'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : trip == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Unable to load trip details.',
                            style: TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadTrip,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Trip Summary',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    StatusBadge(status: trip.status),
                                  ],
                                ),
                                const Divider(height: 22),
                                InfoRow(
                                  icon: Icons.person_outline_rounded,
                                  label: 'Driver',
                                  value:
                                      '${trip.driverName} (${trip.driverCode})',
                                ),
                                InfoRow(
                                  icon: Icons.directions_car_outlined,
                                  label: 'Vehicle',
                                  value:
                                      '${trip.vehicleRegistration} • ${trip.vehicleName}',
                                ),
                                InfoRow(
                                  icon: Icons.place_outlined,
                                  label: 'Route',
                                  value: trip.routeStops.join(' -> '),
                                ),
                                InfoRow(
                                  icon: Icons.logout_rounded,
                                  label: 'Company Departure (IST)',
                                  value: IstDateFormatter.formatDateTime(
                                    trip.exitAt,
                                  ),
                                ),
                                InfoRow(
                                  icon: Icons.login_rounded,
                                  label: 'Company Arrival (IST)',
                                  value: IstDateFormatter.formatDateTime(
                                    trip.entryAt,
                                  ),
                                ),
                                if (trip.exitKm != null || trip.entryKm != null)
                                  InfoRow(
                                    icon: Icons.speed_outlined,
                                    label: 'Odometer (KM)',
                                    value:
                                        'Start: ${trip.exitKm ?? '-'}  |  End: ${trip.entryKm ?? '-'}',
                                  ),
                                if (trip.startFuelLiters != null ||
                                    trip.endFuelLiters != null)
                                  InfoRow(
                                    icon: Icons.local_gas_station_outlined,
                                    label: 'Fuel (Liters)',
                                    value:
                                        'Start: ${trip.startFuelLiters ?? '-'} L  |  End: ${trip.endFuelLiters ?? '-'} L',
                                  ),
                                if (trip.suggestedAverage != null)
                                  InfoRow(
                                    icon: Icons.auto_awesome_outlined,
                                    label: 'Suggested Average',
                                    value:
                                        '${trip.suggestedAverage!.toStringAsFixed(2)} km/L',
                                  ),
                                if (trip.manualAverage != null)
                                  InfoRow(
                                    icon: Icons.calculate_outlined,
                                    label: 'Reported Average',
                                    value:
                                        '${trip.manualAverage!.toStringAsFixed(2)} km/L',
                                  ),
                                if (trip.distanceKm != null)
                                  InfoRow(
                                    icon: Icons.route_outlined,
                                    label: 'Verified Distance',
                                    value:
                                        '${trip.distanceKm!.toStringAsFixed(1)} km',
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _PhotoSection(
                          title: 'Exit Meter Photograph',
                          imageUrl: trip.exitPhotoUrl,
                        ),
                        if (trip.entryPhotoUrl != null &&
                            trip.entryPhotoUrl!.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _PhotoSection(
                            title: 'Entry Meter Photograph',
                            imageUrl: trip.entryPhotoUrl!,
                          ),
                        ],
                        for (final slip in trip.attachments) ...[
                          const SizedBox(height: 14),
                          _PhotoSection(
                            title: slip.label,
                            imageUrl: slip.photoUrl,
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed:
                              _isSharing ? null : () => _shareReport(trip),
                          icon: _isSharing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : const Icon(Icons.share_rounded, size: 20),
                          label: const Text('Share Report (WhatsApp / Apps)'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: () => context.go('/home'),
                          child: const Text('Back to Home'),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _PhotoSection extends StatelessWidget {
  const _PhotoSection({required this.title, required this.imageUrl});

  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const Center(child: CircularProgressIndicator());
                  },
                  errorBuilder: (_, __, ___) => Container(
                    color: AppColors.background,
                    alignment: Alignment.center,
                    child: const Text(
                      'Unable to load photograph',
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
