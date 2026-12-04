import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../core/notifications/trip_reminder_service.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import 'auth_provider.dart';

class SlipAttachmentInput {
  const SlipAttachmentInput({
    required this.label,
    required this.file,
    this.refuelLiters,
    this.amountRs,
  });

  final String label;
  final File file;
  final double? refuelLiters;
  final double? amountRs;
}

class TripDashboardState {
  const TripDashboardState({
    this.activeTrip,
    this.recentTrip,
    this.tripHistory = const [],
    this.completedTripsCount = 0,
    this.totalDistanceKm = 0,
    this.availableVehicles = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final Trip? activeTrip;
  final Trip? recentTrip;
  final List<Trip> tripHistory;
  final int completedTripsCount;
  final double totalDistanceKm;
  final List<Vehicle> availableVehicles;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;

  TripDashboardState copyWith({
    Trip? activeTrip,
    bool clearActiveTrip = false,
    Trip? recentTrip,
    bool clearRecentTrip = false,
    List<Trip>? tripHistory,
    int? completedTripsCount,
    double? totalDistanceKm,
    List<Vehicle>? availableVehicles,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TripDashboardState(
      activeTrip: clearActiveTrip ? null : (activeTrip ?? this.activeTrip),
      recentTrip: clearRecentTrip ? null : (recentTrip ?? this.recentTrip),
      tripHistory: tripHistory ?? this.tripHistory,
      completedTripsCount: completedTripsCount ?? this.completedTripsCount,
      totalDistanceKm: totalDistanceKm ?? this.totalDistanceKm,
      availableVehicles: availableVehicles ?? this.availableVehicles,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class TripNotifier extends StateNotifier<TripDashboardState> {
  TripNotifier(this._apiClient) : super(const TripDashboardState());

  final ApiClient _apiClient;

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _apiClient.dio.get<Map<String, dynamic>>('/api/trips/active'),
        _apiClient.dio.get<Map<String, dynamic>>('/api/trips/history'),
      ]);

      final activeData =
          results[0].data?['data'] as Map<String, dynamic>? ?? {};
      final activeJson = activeData['activeTrip'] as Map<String, dynamic>?;
      final recentJson = activeData['recentTrip'] as Map<String, dynamic>?;

      final historyData =
          results[1].data?['data'] as Map<String, dynamic>? ?? {};
      final rawHistory = historyData['trips'] as List<dynamic>? ?? [];
      final summary = historyData['summary'] as Map<String, dynamic>? ?? {};

      state = state.copyWith(
        activeTrip: activeJson != null ? Trip.fromJson(activeJson) : null,
        clearActiveTrip: activeJson == null,
        recentTrip: recentJson != null ? Trip.fromJson(recentJson) : null,
        clearRecentTrip: recentJson == null,
        tripHistory: rawHistory
            .map((e) => Trip.fromJson(e as Map<String, dynamic>))
            .toList(),
        completedTripsCount: (summary['completedTrips'] as num?)?.toInt() ?? 0,
        totalDistanceKm: (summary['totalDistanceKm'] as num?)?.toDouble() ?? 0,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.mapError(e).message,
      );
    }
  }

  Future<void> loadAvailableVehicles({String? query}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/vehicles/available',
        queryParameters: query != null && query.trim().isNotEmpty
            ? {'q': query.trim()}
            : null,
      );
      final data = response.data?['data'] as Map<String, dynamic>? ?? {};
      final list = data['vehicles'] as List<dynamic>? ?? [];
      final vehicles =
          list.map((e) => Vehicle.fromJson(e as Map<String, dynamic>)).toList();

      state = state.copyWith(availableVehicles: vehicles, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.mapError(e).message,
      );
    }
  }

  Future<Vehicle?> createVehicle({
    required String registrationNumber,
    required String vehicleName,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/vehicles',
        data: {
          'registrationNumber': registrationNumber.trim().toUpperCase(),
          'vehicleName': vehicleName.trim(),
        },
      );
      final vehicleJson =
          response.data?['data']?['vehicle'] as Map<String, dynamic>?;
      if (vehicleJson == null) {
        throw ApiException('Invalid server response when adding vehicle.');
      }
      final vehicle = Vehicle.fromJson(vehicleJson);
      final updatedList = [...state.availableVehicles, vehicle]
        ..sort((a, b) => a.registrationNumber.compareTo(b.registrationNumber));
      state = state.copyWith(
        availableVehicles: updatedList,
        isSubmitting: false,
      );
      return vehicle;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ApiClient.mapError(e).message,
      );
      return null;
    }
  }

  Future<Trip?> addDestination({
    required String tripId,
    required String destination,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/trips/$tripId/destinations',
        data: {'destination': destination.trim()},
      );
      final tripJson = response.data?['data']?['trip'] as Map<String, dynamic>?;
      if (tripJson == null) {
        throw ApiException('Invalid server response when adding destination.');
      }
      final trip = Trip.fromJson(tripJson);
      state = state.copyWith(activeTrip: trip, isSubmitting: false);
      return trip;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ApiClient.mapError(e).message,
      );
      return null;
    }
  }

  Future<Trip?> submitExit({
    required String vehicleId,
    required List<String> destinations,
    required DateTime exitAt,
    required File photoFile,
    String? exitKm,
    String? exitFuelReading,
    String? startFuelLiters,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final cleanedStops =
          destinations.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final formData = FormData.fromMap({
        'vehicleId': vehicleId,
        'destinations': jsonEncode(cleanedStops),
        'destination': cleanedStops.join(' -> '),
        'exitAt': exitAt.toUtc().toIso8601String(),
        if (exitKm != null && exitKm.trim().isNotEmpty) 'exitKm': exitKm.trim(),
        if (exitFuelReading != null && exitFuelReading.trim().isNotEmpty)
          'exitFuelReading': exitFuelReading.trim(),
        if (startFuelLiters != null && startFuelLiters.trim().isNotEmpty)
          'startFuelLiters': startFuelLiters.trim(),
        'photo': await MultipartFile.fromFile(
          photoFile.path,
          filename: 'exit_meter.jpg',
        ),
      });

      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/trips/exit',
        data: formData,
      );
      final tripJson = response.data?['data']?['trip'] as Map<String, dynamic>?;
      if (tripJson == null) {
        throw ApiException('Invalid server response after exit submission.');
      }

      final trip = Trip.fromJson(tripJson);
      await TripReminderService.scheduleEightHourReminder(
        vehicleRegistration: trip.vehicleRegistration,
      );
      state = state.copyWith(
        activeTrip: trip,
        isSubmitting: false,
      );
      return trip;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ApiClient.mapError(e).message,
      );
      return null;
    }
  }

  Future<Trip?> submitEntry({
    required File photoFile,
    required DateTime entryAt,
    String? entryKm,
    String? entryFuelReading,
    String? endFuelLiters,
    String? manualAverage,
    List<SlipAttachmentInput> extraSlips = const [],
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final formData = FormData.fromMap({
        'entryAt': entryAt.toUtc().toIso8601String(),
        if (entryKm != null && entryKm.trim().isNotEmpty)
          'entryKm': entryKm.trim(),
        if (entryFuelReading != null && entryFuelReading.trim().isNotEmpty)
          'entryFuelReading': entryFuelReading.trim(),
        if (endFuelLiters != null && endFuelLiters.trim().isNotEmpty)
          'endFuelLiters': endFuelLiters.trim(),
        if (manualAverage != null && manualAverage.trim().isNotEmpty)
          'manualAverage': manualAverage.trim(),
        if (extraSlips.isNotEmpty)
          'extraLabels':
              jsonEncode(extraSlips.map((s) => s.label.trim()).toList()),
        if (extraSlips.isNotEmpty)
          'extraMeta': jsonEncode(
            extraSlips
                .map((s) => {
                      'label': s.label.trim(),
                      if (s.refuelLiters != null)
                        'refuelLiters': s.refuelLiters,
                      if (s.amountRs != null) 'amountRs': s.amountRs,
                    })
                .toList(),
          ),
        'photo': await MultipartFile.fromFile(
          photoFile.path,
          filename: 'entry_meter.jpg',
        ),
      });

      for (var i = 0; i < extraSlips.length; i++) {
        formData.files.add(
          MapEntry(
            'extraPhotos',
            await MultipartFile.fromFile(
              extraSlips[i].file.path,
              filename: 'slip_${i + 1}.jpg',
            ),
          ),
        );
      }

      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/trips/entry',
        data: formData,
      );
      final tripJson = response.data?['data']?['trip'] as Map<String, dynamic>?;
      if (tripJson == null) {
        throw ApiException('Invalid server response after entry submission.');
      }

      final trip = Trip.fromJson(tripJson);
      await TripReminderService.cancelReminder();
      state = state.copyWith(
        clearActiveTrip: true,
        recentTrip: trip,
        isSubmitting: false,
      );
      return trip;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ApiClient.mapError(e).message,
      );
      return null;
    }
  }

  Future<Trip?> fetchTripById(String tripId) async {
    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/trips/$tripId',
      );
      final tripJson = response.data?['data']?['trip'] as Map<String, dynamic>?;
      if (tripJson == null) return null;
      return Trip.fromJson(tripJson);
    } catch (e) {
      state = state.copyWith(errorMessage: ApiClient.mapError(e).message);
      return null;
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final tripProvider = StateNotifierProvider<TripNotifier, TripDashboardState>(
  (ref) => TripNotifier(ref.watch(apiClientProvider)),
);
