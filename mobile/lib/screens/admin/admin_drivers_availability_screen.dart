import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../providers/auth_provider.dart';

class AdminDriversAvailabilityScreen extends ConsumerStatefulWidget {
  const AdminDriversAvailabilityScreen({super.key});

  @override
  ConsumerState<AdminDriversAvailabilityScreen> createState() =>
      _AdminDriversAvailabilityScreenState();
}

class _AdminDriversAvailabilityScreenState
    extends ConsumerState<AdminDriversAvailabilityScreen> {
  String _statusFilter = '';
  List<Map<String, dynamic>> _drivers = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final response = await api.dio.get<Map<String, dynamic>>(
        '/api/admin/availability/drivers',
        queryParameters: {
          if (_statusFilter.isNotEmpty) 'status': _statusFilter,
        },
      );
      final list = response.data?['data']?['drivers'] as List<dynamic>? ?? [];
      if (mounted) {
        setState(() {
          _drivers = list.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = ApiClient.mapError(e).message;
        });
      }
    }
  }

  Color _chipColor(String status) {
    switch (status) {
      case 'AVAILABLE':
        return AppColors.success;
      case 'ON_TRIP':
        return Colors.blue;
      case 'ABSENT':
      case 'UNAVAILABLE':
        return AppColors.error;
      case 'ON_LEAVE':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final item in const [
                ('', 'All'),
                ('AVAILABLE', 'Available'),
                ('ON_TRIP', 'On Trip'),
                ('NOT_CHECKED_IN', 'Not Checked-In'),
                ('ABSENT', 'Absent'),
                ('ON_LEAVE', 'On Leave'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(item.$2),
                    selected: _statusFilter == item.$1,
                    onSelected: (_) {
                      setState(() => _statusFilter = item.$1);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _drivers.length,
                        itemBuilder: (_, i) {
                          final d = _drivers[i];
                          final liveStatus =
                              (d['liveStatus'] ?? 'NOT_CHECKED_IN').toString();
                          final color = _chipColor(liveStatus);
                          final trip =
                              d['currentTrip'] as Map<String, dynamic>?;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text(
                                '${d['name']} (${d['driverId']})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (d['checkInAt'] != null)
                                    Text(
                                      'Check-In: ${IstDateFormatter.formatCompact(DateTime.parse(d['checkInAt'] as String))}',
                                    ),
                                  if (trip != null)
                                    Text(
                                      'Vehicle: ${trip['vehicleRegistration'] ?? '-'} -> ${trip['destination'] ?? '-'}',
                                    ),
                                ],
                              ),
                              trailing: Chip(
                                label: Text(
                                  liveStatus,
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                backgroundColor: color.withValues(alpha: 0.14),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
