import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../providers/auth_provider.dart';

class AdminVehiclesScreen extends ConsumerStatefulWidget {
  const AdminVehiclesScreen({super.key});

  @override
  ConsumerState<AdminVehiclesScreen> createState() =>
      _AdminVehiclesScreenState();
}

class _AdminVehiclesScreenState extends ConsumerState<AdminVehiclesScreen> {
  final _searchController = TextEditingController();
  String _statusFilter = '';
  List<Map<String, dynamic>> _vehicles = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final response = await api.dio.get<Map<String, dynamic>>(
        '/api/admin/availability/vehicles',
        queryParameters: {
          if (_statusFilter.isNotEmpty) 'status': _statusFilter,
          if (_searchController.text.trim().isNotEmpty)
            'q': _searchController.text.trim(),
        },
      );
      final list = response.data?['data']?['vehicles'] as List<dynamic>? ?? [];
      if (mounted) {
        setState(() {
          _vehicles = list.cast<Map<String, dynamic>>();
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
      case 'MAINTENANCE':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  Future<void> _editVehicle(Map<String, dynamic> v) async {
    final nameCtrl =
        TextEditingController(text: (v['vehicleName'] ?? '').toString());
    String status = (v['storedStatus'] ?? 'AVAILABLE').toString();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit ${v['registrationNumber']}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Model Name'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Vehicle Status'),
                items: const [
                  DropdownMenuItem(
                      value: 'AVAILABLE', child: Text('Available')),
                  DropdownMenuItem(
                      value: 'MAINTENANCE', child: Text('Maintenance')),
                  DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                ],
                onChanged: (val) {
                  if (val != null) setSheetState(() => status = val);
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );

    final updatedName = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (saved != true) return;

    try {
      final api = ref.read(apiClientProvider);
      await api.dio.patch(
        '/api/admin/vehicles/${v['id']}',
        data: {
          'vehicleName': updatedName,
          'status': status,
          'active': status != 'INACTIVE',
        },
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.mapError(e).message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              labelText: 'Search Vehicle No / Model',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _load,
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final item in const [
                ('', 'All'),
                ('AVAILABLE', 'Available'),
                ('ON_TRIP', 'On Trip'),
                ('MAINTENANCE', 'Maintenance'),
                ('INACTIVE', 'Inactive'),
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
                        itemCount: _vehicles.length,
                        itemBuilder: (_, i) {
                          final v = _vehicles[i];
                          final liveStatus =
                              (v['liveStatus'] ?? 'AVAILABLE').toString();
                          final color = _chipColor(liveStatus);
                          final trip =
                              v['currentTrip'] as Map<String, dynamic>?;
                          final warnings =
                              (v['expiryWarnings'] as List<dynamic>? ?? [])
                                  .cast<String>();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              onTap: () => _editVehicle(v),
                              title: Text(
                                '${v['registrationNumber']} • ${v['vehicleName']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (trip != null)
                                    Text(
                                      'Driver: ${trip['driverName'] ?? '-'} • Since: ${trip['exitAt'] != null ? IstDateFormatter.formatCompact(DateTime.parse(trip['exitAt'] as String)) : '-'}',
                                    ),
                                  if (v['lastKnownKm'] != null)
                                    Text('Last KM: ${v['lastKnownKm']} km'),
                                  if (warnings.isNotEmpty)
                                    Text(
                                      warnings.join(' • '),
                                      style: const TextStyle(
                                          color: Colors.orange, fontSize: 12),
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
