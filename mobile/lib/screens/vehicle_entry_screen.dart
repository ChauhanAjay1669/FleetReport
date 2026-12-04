import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../providers/trip_provider.dart';
import '../widgets/info_row.dart';
import '../widgets/photo_capture_card.dart';
import '../widgets/status_badge.dart';

class VehicleEntryScreen extends ConsumerStatefulWidget {
  const VehicleEntryScreen({super.key});

  @override
  ConsumerState<VehicleEntryScreen> createState() => _VehicleEntryScreenState();
}

class _VehicleEntryScreenState extends ConsumerState<VehicleEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _entryKmController = TextEditingController();
  final _entryFuelController = TextEditingController();
  final _picker = ImagePicker();

  File? _photoFile;
  String? _localError;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(tripProvider.notifier).clearError();
        if (ref.read(tripProvider).activeTrip == null) {
          ref.read(tripProvider.notifier).loadDashboard();
        }
      }
    });
  }

  @override
  void dispose() {
    _entryKmController.dispose();
    _entryFuelController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (picked != null && mounted) {
        setState(() {
          _photoFile = File(picked.path);
          _localError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _localError =
              'Camera access was denied or unavailable. Please allow camera permission in Settings.';
        });
      }
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _localError = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_photoFile == null) {
      setState(
        () => _localError = 'Please capture the return odometer & fuel photo.',
      );
      return;
    }

    final trip = await ref.read(tripProvider.notifier).submitEntry(
          photoFile: _photoFile!,
          entryKm: _entryKmController.text,
          entryFuelReading: _entryFuelController.text,
        );

    if (trip != null && mounted) {
      context.go('/trip/${trip.id}', extra: trip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripState = ref.watch(tripProvider);
    final activeTrip = tripState.activeTrip;
    final errorToShow = _localError ?? tripState.errorMessage;

    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle Entry Report')),
      body: SafeArea(
        child: activeTrip == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: tripState.isLoading
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                size: 48, color: AppColors.secondaryText),
                            const SizedBox(height: 12),
                            const Text(
                              'No Active Trip Found',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'You do not have an active trip awaiting vehicle entry.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.secondaryText),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton(
                              onPressed: () => context.go('/home'),
                              child: const Text('Back to Home'),
                            ),
                          ],
                        ),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (errorToShow != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: AppColors.error, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  errorToShow,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Active Trip Summary',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  StatusBadge(status: activeTrip.status),
                                ],
                              ),
                              const Divider(height: 20),
                              InfoRow(
                                icon: Icons.directions_car_outlined,
                                label: 'Vehicle',
                                value:
                                    '${activeTrip.vehicleRegistration} • ${activeTrip.vehicleName}',
                              ),
                              InfoRow(
                                icon: Icons.place_outlined,
                                label: 'Destination',
                                value: activeTrip.destination,
                              ),
                              InfoRow(
                                icon: Icons.logout_rounded,
                                label: 'Exit Time',
                                value: IstDateFormatter.formatDateTime(
                                  activeTrip.exitAt,
                                ),
                              ),
                              InfoRow(
                                icon: Icons.event_available_outlined,
                                label: 'Expected Return',
                                value: IstDateFormatter.formatDateTime(
                                  activeTrip.expectedReturnAt,
                                ),
                              ),
                              if (activeTrip.exitPhotoUrl.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                const Text(
                                  'Exit Meter Photograph',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryText,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Image.network(
                                      activeTrip.exitPhotoUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: AppColors.background,
                                        alignment: Alignment.center,
                                        child: const Text(
                                          'Unable to load exit photo preview',
                                          style: TextStyle(
                                            color: AppColors.secondaryText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      PhotoCaptureCard(
                        title: 'Entry Meter Photograph *',
                        subtitle: 'Must show return odometer & fuel meter',
                        photoFile: _photoFile,
                        isBusy: tripState.isSubmitting,
                        onCaptureCamera: () => _pickImage(ImageSource.camera),
                        onPickGallery: AppConfig.allowGallerySelection
                            ? () => _pickImage(ImageSource.gallery)
                            : null,
                        onRemove: () => setState(() => _photoFile = null),
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Optional Readings (Manually Entered)',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _entryKmController,
                                enabled: !tripState.isSubmitting,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Entry Odometer KM (Optional)',
                                  hintText: 'e.g. 24580',
                                  prefixIcon: Icon(Icons.speed_outlined),
                                ),
                                validator: (val) {
                                  if (val != null && val.trim().isNotEmpty) {
                                    final parsed = double.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter a valid non-negative number.';
                                    }
                                    if (activeTrip.exitKm != null &&
                                        parsed < activeTrip.exitKm!) {
                                      return 'Cannot be less than exit KM (${activeTrip.exitKm}).';
                                    }
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _entryFuelController,
                                enabled: !tripState.isSubmitting,
                                decoration: const InputDecoration(
                                  labelText: 'Return Fuel Level (Optional)',
                                  hintText: 'e.g. 1/2',
                                  prefixIcon:
                                      Icon(Icons.local_gas_station_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: tripState.isSubmitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                        ),
                        child: tripState.isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                              )
                            : const Text('Submit Vehicle Entry'),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
