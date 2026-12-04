import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../providers/attendance_provider.dart';
import '../providers/trip_provider.dart';
import '../widgets/photo_capture_card.dart';

class VehicleExitScreen extends ConsumerStatefulWidget {
  const VehicleExitScreen({super.key});

  @override
  ConsumerState<VehicleExitScreen> createState() => _VehicleExitScreenState();
}

class _VehicleExitScreenState extends ConsumerState<VehicleExitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _vehicleSearchController = TextEditingController();
  final List<TextEditingController> _destinationControllers = [
    TextEditingController(),
  ];
  final _exitKmController = TextEditingController();
  final _exitFuelController = TextEditingController();
  final _startFuelLitersController = TextEditingController();
  final _picker = ImagePicker();

  String? _selectedVehicleId;
  String _vehicleSearchQuery = '';
  DateTime _departureTime = DateTime.now();
  File? _photoFile;
  String? _localError;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(tripProvider.notifier).clearError();
        ref.read(tripProvider.notifier).loadAvailableVehicles();
        ref.read(attendanceProvider.notifier).loadToday();
      }
    });
  }

  @override
  void dispose() {
    _vehicleSearchController.dispose();
    for (final c in _destinationControllers) {
      c.dispose();
    }
    _exitKmController.dispose();
    _exitFuelController.dispose();
    _startFuelLitersController.dispose();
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

  Future<void> _pickDepartureDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _departureTime,
      firstDate: now.subtract(const Duration(days: 7)),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(() {
        _departureTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _departureTime.hour,
          _departureTime.minute,
        );
      });
    }
  }

  Future<void> _pickDepartureTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departureTime),
    );
    if (picked != null && mounted) {
      setState(() {
        _departureTime = DateTime(
          _departureTime.year,
          _departureTime.month,
          _departureTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _showAddVehicleDialog() async {
    final regController = TextEditingController();
    final modelController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Shared Vehicle'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: regController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Number *',
                  hintText: 'e.g. GJ01AB1234',
                ),
                validator: (v) => (v == null || v.trim().length < 4)
                    ? 'Enter valid vehicle number'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: modelController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Model Name *',
                  hintText: 'e.g. Tata Ace Gold',
                ),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Enter vehicle model name'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final vehicle = await ref.read(tripProvider.notifier).createVehicle(
            registrationNumber: regController.text,
            vehicleName: modelController.text,
          );
      if (vehicle != null && mounted) {
        setState(() {
          _selectedVehicleId = vehicle.id;
          _vehicleSearchQuery = '';
          _vehicleSearchController.clear();
        });
      }
    }
    regController.dispose();
    modelController.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _localError = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_selectedVehicleId == null) {
      setState(() => _localError = 'Please select an available vehicle.');
      return;
    }

    final stops = _destinationControllers
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (stops.isEmpty) {
      setState(() => _localError = 'Please enter at least one destination.');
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
          destinations: stops,
          exitAt: _departureTime,
          photoFile: _photoFile!,
          exitKm: _exitKmController.text,
          exitFuelReading: _exitFuelController.text,
          startFuelLiters: _startFuelLitersController.text,
        );

    if (trip != null && mounted) {
      context.go('/trip/${trip.id}', extra: trip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripState = ref.watch(tripProvider);
    final attendanceState = ref.watch(attendanceProvider);
    final isCheckedIn = attendanceState.isCheckedInToday;
    final q = _vehicleSearchQuery.trim().toLowerCase();
    final filteredVehicles = tripState.availableVehicles.where((v) {
      if (q.isEmpty) return true;
      return v.registrationNumber.toLowerCase().contains(q) ||
          v.vehicleName.toLowerCase().contains(q);
    }).toList();

    final dropdownValue =
        filteredVehicles.any((v) => v.id == _selectedVehicleId)
            ? _selectedVehicleId
            : null;
    final errorToShow = _localError ?? tripState.errorMessage;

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
                if (!isCheckedIn && !attendanceState.isLoading) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade700),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: Colors.amber, size: 22),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Pehle Home screen par jaakar aaj ki Attendance Check-In karein, tabhi trip start ho payegi.',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Vehicle & Route',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            TextButton.icon(
                              onPressed: tripState.isSubmitting
                                  ? null
                                  : _showAddVehicleDialog,
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 18),
                              label: const Text('Add Vehicle'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _vehicleSearchController,
                          enabled: !tripState.isSubmitting,
                          onChanged: (val) =>
                              setState(() => _vehicleSearchQuery = val),
                          decoration: InputDecoration(
                            labelText: 'Search Vehicle No / Model',
                            hintText: 'Type MH12 or Tata Ace...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _vehicleSearchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _vehicleSearchController.clear();
                                      setState(() => _vehicleSearchQuery = '');
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('${filteredVehicles.length}_$q'),
                          initialValue: dropdownValue,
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
                          items: filteredVehicles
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
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Destinations (Multiple Stops) *',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: tripState.isSubmitting ||
                                      _destinationControllers.length >= 10
                                  ? null
                                  : () => setState(() => _destinationControllers
                                      .add(TextEditingController())),
                              icon: const Icon(Icons.add_location_alt_outlined,
                                  size: 18),
                              label: const Text('Add Stop'),
                            ),
                          ],
                        ),
                        ...List.generate(_destinationControllers.length, (i) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _destinationControllers[i],
                                    enabled: !tripState.isSubmitting,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: InputDecoration(
                                      labelText: i == 0
                                          ? 'Destination 1 *'
                                          : 'Destination ${i + 1}',
                                      hintText: 'e.g. Ahmedabad / Vadodara',
                                      prefixIcon:
                                          const Icon(Icons.place_outlined),
                                    ),
                                    validator: i == 0
                                        ? (val) => (val == null ||
                                                val.trim().isEmpty)
                                            ? 'Please enter at least 1 destination.'
                                            : null
                                        : null,
                                  ),
                                ),
                                if (_destinationControllers.length > 1)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      color: AppColors.error,
                                    ),
                                    onPressed: tripState.isSubmitting
                                        ? null
                                        : () {
                                            setState(() {
                                              final removed =
                                                  _destinationControllers
                                                      .removeAt(i);
                                              removed.dispose();
                                            });
                                          },
                                  ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 6),
                        const Text(
                          'Company Departure Time (Company se jane ka time)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: tripState.isSubmitting
                                    ? null
                                    : _pickDepartureDate,
                                icon: const Icon(Icons.calendar_today_outlined,
                                    size: 18),
                                label: Text(
                                  '${_departureTime.day.toString().padLeft(2, '0')}/${_departureTime.month.toString().padLeft(2, '0')}/${_departureTime.year}',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: tripState.isSubmitting
                                    ? null
                                    : _pickDepartureTime,
                                icon: const Icon(Icons.access_time_rounded,
                                    size: 18),
                                label: Text(
                                  TimeOfDay.fromDateTime(_departureTime)
                                      .format(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Selected: ${IstDateFormatter.formatDateTime(_departureTime)} • 8h reminder auto-scheduled',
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
                          'Odometer & Starting Fuel (Optional)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _exitKmController,
                          enabled: !tripState.isSubmitting,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Starting KM (Odometer)',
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
                          controller: _startFuelLitersController,
                          enabled: !tripState.isSubmitting,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Starting Fuel (Liters)',
                            hintText: 'e.g. 25.0',
                            prefixIcon: Icon(Icons.local_gas_station_outlined),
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
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _exitFuelController,
                          enabled: !tripState.isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Fuel Gauge Note (Optional)',
                            hintText: 'e.g. 3/4 or Full',
                            prefixIcon: Icon(Icons.notes_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed:
                      (tripState.isSubmitting || !isCheckedIn) ? null : _submit,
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
