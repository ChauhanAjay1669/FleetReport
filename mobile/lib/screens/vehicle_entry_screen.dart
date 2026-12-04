import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../models/trip.dart';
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
  final _endFuelLitersController = TextEditingController();
  final _manualAverageController = TextEditingController();
  final _picker = ImagePicker();

  DateTime _arrivalTime = DateTime.now();
  File? _photoFile;
  final List<SlipAttachmentInput> _extraSlips = [];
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
    _endFuelLitersController.dispose();
    _manualAverageController.dispose();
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

  Future<void> _addExtraSlip() async {
    if (_extraSlips.length >= 5) {
      setState(() => _localError = 'Maximum 5 extra slip photos allowed.');
      return;
    }

    final labelController = TextEditingController();
    final refuelController = TextEditingController();
    final amountController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Slip / Extra Photo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Photo Name / Label *',
                hintText: 'e.g. Petrol Slip, Toll Receipt',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refuelController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Refuel Liters (Optional)',
                hintText: 'e.g. 15',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Amount Rs (Optional)',
                hintText: 'e.g. 1500',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (labelController.text.trim().isNotEmpty) {
                Navigator.of(ctx).pop(true);
              }
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 42)),
            child: const Text('Next'),
          ),
        ],
      ),
    );
    final label = labelController.text.trim();
    final refuel = double.tryParse(refuelController.text.trim());
    final amount = double.tryParse(amountController.text.trim());
    labelController.dispose();
    refuelController.dispose();
    amountController.dispose();

    if (confirmed != true || label.isEmpty || !mounted) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Capture with Camera'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (picked != null && mounted) {
        setState(() {
          _extraSlips.add(
            SlipAttachmentInput(
              label: label,
              file: File(picked.path),
              refuelLiters: refuel,
              amountRs: amount,
            ),
          );
          _localError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _localError =
              'Unable to pick slip image. Check camera/storage permissions.';
        });
      }
    }
  }

  Future<void> _pickArrivalDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _arrivalTime,
      firstDate: now.subtract(const Duration(days: 14)),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(() {
        _arrivalTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _arrivalTime.hour,
          _arrivalTime.minute,
        );
      });
    }
  }

  Future<void> _pickArrivalTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_arrivalTime),
    );
    if (picked != null && mounted) {
      setState(() {
        _arrivalTime = DateTime(
          _arrivalTime.year,
          _arrivalTime.month,
          _arrivalTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  double? _computeSuggestedAverage(Trip activeTrip) {
    final exitKm = activeTrip.exitKm;
    final startFuel = activeTrip.startFuelLiters;
    final entryKm = double.tryParse(_entryKmController.text.trim());
    final endFuel = double.tryParse(_endFuelLitersController.text.trim());

    if (exitKm == null ||
        startFuel == null ||
        entryKm == null ||
        endFuel == null) {
      return null;
    }
    final totalRefuel = _extraSlips.fold<double>(
      0,
      (sum, s) => sum + (s.refuelLiters ?? 0),
    );
    final fuelUsed = startFuel + totalRefuel - endFuel;
    if (entryKm <= exitKm || fuelUsed <= 0) return null;
    return (entryKm - exitKm) / fuelUsed;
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
          entryAt: _arrivalTime,
          entryKm: _entryKmController.text,
          entryFuelReading: _entryFuelController.text,
          endFuelLiters: _endFuelLitersController.text,
          manualAverage: _manualAverageController.text,
          extraSlips: _extraSlips,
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
    final suggestedAvg =
        activeTrip != null ? _computeSuggestedAverage(activeTrip) : null;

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
                                label: 'Route',
                                value: activeTrip.routeStops.join(' -> '),
                              ),
                              InfoRow(
                                icon: Icons.logout_rounded,
                                label: 'Company Departure',
                                value: IstDateFormatter.formatDateTime(
                                  activeTrip.exitAt,
                                ),
                              ),
                              if (activeTrip.exitKm != null)
                                InfoRow(
                                  icon: Icons.speed_outlined,
                                  label: 'Starting KM',
                                  value: '${activeTrip.exitKm}',
                                ),
                              if (activeTrip.startFuelLiters != null)
                                InfoRow(
                                  icon: Icons.local_gas_station_outlined,
                                  label: 'Starting Fuel',
                                  value: '${activeTrip.startFuelLiters} L',
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Company Arrival Time (Manual)',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: tripState.isSubmitting
                                          ? null
                                          : _pickArrivalDate,
                                      icon: const Icon(
                                          Icons.calendar_today_outlined,
                                          size: 18),
                                      label: Text(
                                        '${_arrivalTime.day.toString().padLeft(2, '0')}/${_arrivalTime.month.toString().padLeft(2, '0')}/${_arrivalTime.year}',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: tripState.isSubmitting
                                          ? null
                                          : _pickArrivalTime,
                                      icon: const Icon(
                                          Icons.access_time_rounded,
                                          size: 18),
                                      label: Text(
                                        TimeOfDay.fromDateTime(_arrivalTime)
                                            .format(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Selected: ${IstDateFormatter.formatDateTime(_arrivalTime)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.secondaryText,
                                ),
                              ),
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
                                'Odometer, Fuel & Average',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _entryKmController,
                                enabled: !tripState.isSubmitting,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Ending KM (Odometer)',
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
                                controller: _endFuelLitersController,
                                enabled: !tripState.isSubmitting,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Ending Fuel (Liters)',
                                  hintText: 'e.g. 12.5',
                                  prefixIcon:
                                      Icon(Icons.local_gas_station_outlined),
                                ),
                                validator: (val) {
                                  if (val != null && val.trim().isNotEmpty) {
                                    final parsed = double.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter valid fuel liters.';
                                    }
                                  }
                                  return null;
                                },
                              ),
                              if (suggestedAvg != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryNavy
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.auto_awesome_rounded,
                                          size: 18,
                                          color: AppColors.primaryNavy),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Suggested Avg: ${suggestedAvg.toStringAsFixed(2)} km/L',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primaryNavy,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          _manualAverageController.text =
                                              suggestedAvg.toStringAsFixed(2);
                                        },
                                        child: const Text('Use'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _manualAverageController,
                                enabled: !tripState.isSubmitting,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Manual Average (km/L, Optional)',
                                  hintText: 'e.g. 14.5',
                                  prefixIcon: Icon(Icons.calculate_outlined),
                                ),
                                validator: (val) {
                                  if (val != null && val.trim().isNotEmpty) {
                                    final parsed = double.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter valid non-negative average.';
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
                                  labelText: 'Fuel Gauge Note (Optional)',
                                  hintText: 'e.g. 1/2',
                                  prefixIcon: Icon(Icons.notes_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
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
                                    'Petrol Slips & Extra Photos',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  TextButton.icon(
                                    onPressed: tripState.isSubmitting
                                        ? null
                                        : _addExtraSlip,
                                    icon: const Icon(Icons.add_a_photo_outlined,
                                        size: 18),
                                    label: const Text('Add Slip'),
                                  ),
                                ],
                              ),
                              if (_extraSlips.isEmpty)
                                const Text(
                                  'Optional: Add petrol slips, toll receipts, or other photos with custom names.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.secondaryText,
                                  ),
                                )
                              else
                                ...List.generate(_extraSlips.length, (i) {
                                  final slip = _extraSlips[i];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                        slip.file,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    title: Text(slip.label),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          color: AppColors.error),
                                      onPressed: tripState.isSubmitting
                                          ? null
                                          : () => setState(
                                              () => _extraSlips.removeAt(i)),
                                    ),
                                  );
                                }),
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
