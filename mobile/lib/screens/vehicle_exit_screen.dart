import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../providers/trip_provider.dart';
import '../widgets/photo_capture_card.dart';

class VehicleExitScreen extends ConsumerStatefulWidget {
  const VehicleExitScreen({super.key});

  @override
  ConsumerState<VehicleExitScreen> createState() => _VehicleExitScreenState();
}

class _VehicleExitScreenState extends ConsumerState<VehicleExitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _destinationController = TextEditingController();
  final _exitKmController = TextEditingController();
  final _exitFuelController = TextEditingController();
  final _picker = ImagePicker();

  String? _selectedVehicleId;
  DateTime? _expectedDate;
  TimeOfDay? _expectedTime;
  File? _photoFile;
  String? _localError;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(tripProvider.notifier).clearError();
        ref.read(tripProvider.notifier).loadAvailableVehicles();
      }
    });
  }

  @override
  void dispose() {
    _destinationController.dispose();
    _exitKmController.dispose();
    _exitFuelController.dispose();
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

  Future<void> _pickReturnDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expectedDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) {
      setState(() => _expectedDate = picked);
    }
  }

  Future<void> _pickReturnTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _expectedTime ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      setState(() => _expectedTime = picked);
    }
  }

  DateTime? get _combinedExpectedReturn {
    if (_expectedDate == null || _expectedTime == null) return null;
    return DateTime(
      _expectedDate!.year,
      _expectedDate!.month,
      _expectedDate!.day,
      _expectedTime!.hour,
      _expectedTime!.minute,
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _localError = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_selectedVehicleId == null) {
      setState(() => _localError = 'Please select an available vehicle.');
      return;
    }

    final expectedReturn = _combinedExpectedReturn;
    if (expectedReturn == null) {
      setState(
        () => _localError = 'Please select expected return date and time.',
      );
      return;
    }

    if (_photoFile == null) {
      setState(
        () => _localError = 'Please capture the exit odometer & fuel photo.',
      );
      return;
    }

    final trip = await ref.read(tripProvider.notifier).submitExit(
          vehicleId: _selectedVehicleId!,
          destination: _destinationController.text,
          expectedReturnAt: expectedReturn,
          photoFile: _photoFile!,
          exitKm: _exitKmController.text,
          exitFuelReading: _exitFuelController.text,
        );

    if (trip != null && mounted) {
      context.go('/trip/${trip.id}', extra: trip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripState = ref.watch(tripProvider);
    final vehicles = tripState.availableVehicles;
    final errorToShow = _localError ?? tripState.errorMessage;
    final expectedReturn = _combinedExpectedReturn;

    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle Exit Report')),
      body: SafeArea(
        child: SingleChildScrollView(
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
                        Text(
                          'Trip Details',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedVehicleId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Select Vehicle *',
                            prefixIcon:
                                const Icon(Icons.directions_car_outlined),
                            suffixIcon: tripState.isLoading
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    icon: const Icon(Icons.refresh_rounded),
                                    onPressed: tripState.isSubmitting
                                        ? null
                                        : () => ref
                                            .read(tripProvider.notifier)
                                            .loadAvailableVehicles(),
                                  ),
                          ),
                          items: vehicles
                              .map(
                                (v) => DropdownMenuItem<String>(
                                  value: v.id,
                                  child: Text(
                                    '${v.registrationNumber} — ${v.vehicleName}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: tripState.isSubmitting
                              ? null
                              : (val) =>
                                  setState(() => _selectedVehicleId = val),
                          validator: (val) => val == null
                              ? 'Please select an available vehicle.'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _destinationController,
                          enabled: !tripState.isSubmitting,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Destination *',
                            hintText: 'e.g. Pune Central Warehouse',
                            prefixIcon: Icon(Icons.place_outlined),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter the destination.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: tripState.isSubmitting
                                    ? null
                                    : _pickReturnDate,
                                icon: const Icon(Icons.calendar_today_outlined,
                                    size: 18),
                                label: Text(
                                  _expectedDate == null
                                      ? 'Return Date *'
                                      : '${_expectedDate!.day.toString().padLeft(2, '0')}/${_expectedDate!.month.toString().padLeft(2, '0')}/${_expectedDate!.year}',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: tripState.isSubmitting
                                    ? null
                                    : _pickReturnTime,
                                icon: const Icon(Icons.access_time_rounded,
                                    size: 18),
                                label: Text(
                                  _expectedTime == null
                                      ? 'Return Time *'
                                      : _expectedTime!.format(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (expectedReturn != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Expected return: ${IstDateFormatter.formatDateTime(expectedReturn)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                PhotoCaptureCard(
                  title: 'Exit Meter Photograph *',
                  subtitle: 'Must show odometer & fuel meter clearly',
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
                          controller: _exitKmController,
                          enabled: !tripState.isSubmitting,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Exit Odometer KM (Optional)',
                            hintText: 'e.g. 24510',
                            prefixIcon: Icon(Icons.speed_outlined),
                          ),
                          validator: (val) {
                            if (val != null && val.trim().isNotEmpty) {
                              final parsed = double.tryParse(val.trim());
                              if (parsed == null || parsed < 0) {
                                return 'Enter a valid non-negative number.';
                              }
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _exitFuelController,
                          enabled: !tripState.isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Fuel Level (Optional)',
                            hintText: 'e.g. 3/4 or Full',
                            prefixIcon: Icon(Icons.local_gas_station_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: tripState.isSubmitting ? null : _submit,
                  child: tripState.isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('Submit Vehicle Exit'),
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
