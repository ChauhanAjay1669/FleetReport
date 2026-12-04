import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/driver.dart';
import '../../providers/auth_provider.dart';

class AdminDriversScreen extends ConsumerStatefulWidget {
  const AdminDriversScreen({
    super.key,
    this.onPendingCountChanged,
  });

  final ValueChanged<int>? onPendingCountChanged;

  @override
  ConsumerState<AdminDriversScreen> createState() => _AdminDriversScreenState();
}

class _AdminDriversScreenState extends ConsumerState<AdminDriversScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _statuses = [
    'PENDING',
    'APPROVED',
    'REJECTED',
    'SUSPENDED',
  ];

  late final TabController _tabController;
  final _searchController = TextEditingController();

  List<Driver> _drivers = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _statuses.length, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _loadDrivers();
      }
    });
    Future.microtask(_loadDrivers);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String get _currentStatus => _statuses[_tabController.index];

  Future<void> _loadDrivers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final response = await api.dio.get<Map<String, dynamic>>(
        '/api/admin/drivers',
        queryParameters: {
          'status': _currentStatus,
          if (_searchController.text.trim().isNotEmpty)
            'q': _searchController.text.trim(),
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>? ?? {};
      final rawList = data['drivers'] as List<dynamic>? ?? [];
      final pendingCount = (data['pendingCount'] as num?)?.toInt() ?? 0;
      widget.onPendingCountChanged?.call(pendingCount);

      if (mounted) {
        setState(() {
          _drivers = rawList
              .map((e) => Driver.fromJson(e as Map<String, dynamic>))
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

  Future<void> _approveDriver(Driver driver) async {
    try {
      final api = ref.read(apiClientProvider);
      await api.dio.patch('/api/admin/drivers/${driver.id}/approve');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${driver.name} approved.')),
        );
      }
      await _loadDrivers();
    } catch (e) {
      _showError(ApiClient.mapError(e).message);
    }
  }

  Future<void> _rejectDriver(Driver driver) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reject ${driver.name}'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(
            labelText: 'Rejection Reason',
            hintText: 'e.g. Invalid Driver ID or unverified',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(90, 40),
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true) return;

    try {
      final api = ref.read(apiClientProvider);
      await api.dio.patch(
        '/api/admin/drivers/${driver.id}/reject',
        data: {'reason': reason},
      );
      await _loadDrivers();
    } catch (e) {
      _showError(ApiClient.mapError(e).message);
    }
  }

  Future<void> _suspendOrReactivate(Driver driver) async {
    final isSuspended = driver.status == 'SUSPENDED';
    final endpoint = isSuspended
        ? '/api/admin/drivers/${driver.id}/reactivate'
        : '/api/admin/drivers/${driver.id}/suspend';
    try {
      final api = ref.read(apiClientProvider);
      await api.dio.patch(endpoint);
      await _loadDrivers();
    } catch (e) {
      _showError(ApiClient.mapError(e).message);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: AppColors.primaryNavy,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: const [
              Tab(text: 'Pending'),
              Tab(text: 'Approved'),
              Tab(text: 'Rejected'),
              Tab(text: 'Suspended'),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: TextField(
            controller: _searchController,
            onSubmitted: (_) => _loadDrivers(),
            decoration: InputDecoration(
              labelText: 'Search drivers (ID, Name, Phone)',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadDrivers,
              ),
            ),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _loadDrivers,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _drivers.isEmpty
                      ? Center(
                          child: Text(
                            'No $_currentStatus drivers found.',
                            style:
                                const TextStyle(color: AppColors.secondaryText),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadDrivers,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _drivers.length,
                            itemBuilder: (_, i) {
                              final d = _drivers[i];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${d.name} (${d.driverId})',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                          Chip(
                                            label: Text(
                                              d.status,
                                              style:
                                                  const TextStyle(fontSize: 11),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (d.phone != null &&
                                          d.phone!.isNotEmpty)
                                        Text(
                                          'Phone: ${d.phone}',
                                          style: const TextStyle(
                                            color: AppColors.secondaryText,
                                            fontSize: 13,
                                          ),
                                        ),
                                      if (d.rejectionReason != null &&
                                          d.rejectionReason!.isNotEmpty)
                                        Text(
                                          'Reason: ${d.rejectionReason}',
                                          style: const TextStyle(
                                            color: AppColors.error,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          if (d.status == 'PENDING' ||
                                              d.status == 'REJECTED')
                                            ElevatedButton.icon(
                                              onPressed: () =>
                                                  _approveDriver(d),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.success,
                                                minimumSize:
                                                    const Size(110, 38),
                                              ),
                                              icon: const Icon(
                                                  Icons.check_rounded,
                                                  size: 18),
                                              label: const Text('Approve'),
                                            ),
                                          if (d.status == 'PENDING')
                                            OutlinedButton.icon(
                                              onPressed: () => _rejectDriver(d),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.error,
                                                minimumSize:
                                                    const Size(100, 38),
                                              ),
                                              icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 18),
                                              label: const Text('Reject'),
                                            ),
                                          if (d.status == 'APPROVED' &&
                                              !d.isAdmin)
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _suspendOrReactivate(d),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.error,
                                                minimumSize:
                                                    const Size(110, 38),
                                              ),
                                              icon: const Icon(
                                                  Icons.block_rounded,
                                                  size: 18),
                                              label: const Text('Suspend'),
                                            ),
                                          if (d.status == 'SUSPENDED')
                                            ElevatedButton.icon(
                                              onPressed: () =>
                                                  _suspendOrReactivate(d),
                                              style: ElevatedButton.styleFrom(
                                                minimumSize:
                                                    const Size(120, 38),
                                              ),
                                              icon: const Icon(
                                                  Icons.refresh_rounded,
                                                  size: 18),
                                              label: const Text('Reactivate'),
                                            ),
                                        ],
                                      ),
                                    ],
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
