import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/report_formatter.dart';
import '../models/trip.dart';

class TripReportCard extends StatelessWidget {
  const TripReportCard({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final distance = TripReportFormatter.computeTotalDistance(trip);
    final fuelUsed = TripReportFormatter.computeFuelUsed(trip);
    final avg = trip.manualAverage ?? trip.suggestedAverage;
    final stops = [
      'Company',
      ...trip.routeStops,
      if (trip.isCompleted) 'Company'
    ];

    return Container(
      width: 380,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: AppColors.primaryNavy.withValues(alpha: 0.15)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: const BoxDecoration(
              color: AppColors.primaryNavy,
              borderRadius: BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 24,
                        height: 24,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'FLEETREPORT',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: trip.isCompleted
                        ? AppColors.success
                        : AppColors.accentBlue,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    trip.status,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${trip.vehicleRegistration} • ${trip.vehicleName}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Driver: ${trip.driverName} (${trip.driverCode})',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryText,
                  ),
                ),
                const Divider(height: 20),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 0; i < stops.length; i++) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: i == 0
                                ? AppColors.error
                                : (i == stops.length - 1
                                    ? AppColors.success
                                    : AppColors.accentBlue),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            stops[i],
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (i < stops.length - 1)
                        const Icon(Icons.arrow_forward_rounded,
                            size: 14, color: AppColors.secondaryText),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        label: 'Distance',
                        value: distance != null
                            ? '${TripReportFormatter.formatNumber(distance)} km'
                            : '—',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'Fuel Used',
                        value: fuelUsed != null
                            ? '${TripReportFormatter.formatNumber(fuelUsed)} L'
                            : '—',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'Average',
                        value: avg != null
                            ? '${avg.toStringAsFixed(1)} km/L'
                            : '—',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Out: ${IstDateFormatter.formatCompact(trip.exitAt)}${trip.entryAt != null ? '  •  In: ${IstDateFormatter.formatCompact(trip.entryAt)}' : ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                ),
                if (trip.attachments.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Slips: ${trip.attachments.map((a) => a.label).join(', ')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primaryNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const Divider(height: 18),
                Text(
                  'Generated by FleetReport • ${IstDateFormatter.formatCompact(DateTime.now())}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
