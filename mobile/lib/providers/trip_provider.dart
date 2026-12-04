import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import 'auth_provider.dart';

class TripDashboardState {
  const TripDashboardState({
    this.activeTrip,
    this.recentTrip,
    this.availableVehicles = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final Trip? activeTrip;
  final Trip? recentTrip;
  final List<Vehicle> availableVehicles;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;

  TripDashboardState copyWith({
    Trip? activeTrip,
    bool clearActiveTrip = false,
    Trip? recentTrip,
    bool clearRecentTrip = false,
    List<Vehicle>? availableVehicles,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TripDashboardState(
      activeTrip: clearActiveTrip ? null : (activeTrip ?? this.activeTrip),
      recentTrip: clearRecentTrip ? null : (recentTrip ?? this.recentTrip),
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
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/trips/active',
      );
      final data = response.data?['data'] as Map<String, dynamic>? ?? {};
      final activeJson = data['activeTrip'] as Map<String, dynamic>?;
      final recentJson = data['recentTrip'] as Map<String, dynamic>?;

      state = state.copyWith(
        activeTrip: activeJson != null ? Trip.fromJson(activeJson) : null,
        clearActiveTrip: activeJson == null,
        recentTrip: recentJson != null ? Trip.fromJson(recentJson) : null,
        clearRecentTrip: recentJson == null,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.mapError(e).message,
      );
    }
  }

  Future<void> loadAvailableVehicles() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/vehicles/available',
      );
      final data = response.data?['data'] as Map<String, dynamic>? ?? {};
      final list = data['vehicles'] as List<dynamic>? ?? [];
      final vehicles = list
          .map((e) => Vehicle.fromJson(e as Map<String, dynamic>))
          .toList();

      state = state.copyWith(availableVehicles: vehicles, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.mapError(e).message,
      );
    }
  }

  Future<Trip?> submitExit({
    required String vehicleId,
    required String destination,
    required DateTime expectedReturnAt,
    required File photoFile,
    String? exitKm,
    String? exitFuelReading,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final formData = FormData.fromMap({
        'vehicleId': vehicleId,
        'destination': destination.trim(),
        'expectedReturnAt': expectedReturnAt.toUtc().toIso8601String(),
        if (exitKm != null && exitKm.trim().isNotEmpty) 'exitKm': exitKm.trim(),
        if (exitFuelReading != null && exitFuelReading.trim().isNotEmpty)
          'exitFuelReading': exitFuelReading.trim(),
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
    String? entryKm,
    String? entryFuelReading,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final formData = FormData.fromMap({
        if (entryKm != null && entryKm.trim().isNotEmpty)
          'entryKm': entryKm.trim(),
        if (entryFuelReading != null && entryFuelReading.trim().isNotEmpty)
          'entryFuelReading': entryFuelReading.trim(),
        'photo': await MultipartFile.fromFile(
          photoFile.path,
          filename: 'entry_meter.jpg',
        ),
      });

      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/trips/entry',
        data: formData,
      );
      final tripJson = response.data?['data']?['trip'] as Map<String, dynamic>?;
      if (tripJson == null) {
        throw ApiException('Invalid server response after entry submission.');
      }

      final trip = Trip.fromJson(tripJson);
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
