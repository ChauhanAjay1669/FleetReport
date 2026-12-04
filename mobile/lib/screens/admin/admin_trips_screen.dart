import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/trip.dart';
import '../../providers/auth_provider.dart';

class AdminTripsScreen extends ConsumerStatefulWidget {
  const AdminTripsScreen({super.key});

  @override
  ConsumerState<AdminTripsScreen> createState() => _AdminTripsScreenState();
}

class _AdminTripsScreenState extends ConsumerState<AdminTripsScreen> {
  String _statusFilter = '';
  DateTimeRange? _dateRange;
  List<Trip> _trips = [];
  bool _isLoading = true;
  bool _isExporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Map<String, dynamic> get _queryParams => {
        if (_statusFilter.isNotEmpty) 'status': _statusFilter,
        if (_dateRange != null)
          'from': _dateRange!.start.toIso8601String().split('T').first,
        if (_dateRange != null)
          'to': _dateRange!.end.toIso8601String().split('T').first,
      };

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final response = await api.dio.get<Map<String, dynamic>>(
        '/api/admin/trips',
        queryParameters: _queryParams,
      );
      final list = response.data?['data']?['trips'] as List<dynamic>? ?? [];
      if (mounted) {
        setState(() {
          _trips = list
              .map((e) => Trip.fromJson(e as Map<String, dynamic>))
              .toList();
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

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
      await _load();
    }
  }

  Future<void> _exportCsv() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final api = ref.read(apiClientProvider);
      final response = await api.dio.get<String>(
        '/api/admin/trips/export.csv',
        queryParameters: _queryParams,
      );
      final csv = response.data ?? '';
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/fleetreport_trips.csv');
      await file.writeAsString(csv);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'FleetReport Trips Export',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.mapError(e).message)),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDateRange,
                  icon: const Icon(Icons.date_range_outlined, size: 18),
                  label: Text(
                    _dateRange == null
                        ? 'Date Filter'
                        : '${_dateRange!.start.day}/${_dateRange!.start.month} - ${_dateRange!.end.day}/${_dateRange!.end.month}',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _isExporting ? null : _exportCsv,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(120, 42),
                ),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(_isExporting ? 'Exporting...' : 'Export CSV'),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final item in const [
                ('', 'All'),
                ('OUT', 'Active (OUT)'),
                ('COMPLETED', 'Completed'),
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
                        itemCount: _trips.length,
                        itemBuilder: (_, i) {
                          final t = _trips[i];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              onTap: () =>
                                  context.push('/trip/${t.id}', extra: t),
                              title: Text(
                                '${t.vehicleRegistration} • ${t.driverName}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '${t.routeStops.join(' -> ')}\nOut: ${IstDateFormatter.formatCompact(t.exitAt)}',
                              ),
                              isThreeLine: true,
                              trailing: Chip(
                                label: Text(
                                  t.status,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: t.isOut
                                        ? Colors.blue
                                        : AppColors.success,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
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
