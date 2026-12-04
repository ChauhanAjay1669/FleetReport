import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/attendance.dart';
import 'auth_provider.dart';

class AttendanceState {
  const AttendanceState({
    this.todayDateKey,
    this.todayRecord,
    this.monthlyRecords = const [],
    this.monthlySummary = const {},
    this.selectedMonth,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final String? todayDateKey;
  final AttendanceRecord? todayRecord;
  final List<AttendanceRecord> monthlyRecords;
  final Map<String, int> monthlySummary;
  final String? selectedMonth;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;

  bool get isCheckedInToday => todayRecord?.isPresent ?? false;

  AttendanceState copyWith({
    String? todayDateKey,
    AttendanceRecord? todayRecord,
    bool clearTodayRecord = false,
    List<AttendanceRecord>? monthlyRecords,
    Map<String, int>? monthlySummary,
    String? selectedMonth,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AttendanceState(
      todayDateKey: todayDateKey ?? this.todayDateKey,
      todayRecord: clearTodayRecord ? null : (todayRecord ?? this.todayRecord),
      monthlyRecords: monthlyRecords ?? this.monthlyRecords,
      monthlySummary: monthlySummary ?? this.monthlySummary,
      selectedMonth: selectedMonth ?? this.selectedMonth,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AttendanceNotifier extends StateNotifier<AttendanceState> {
  AttendanceNotifier(this._apiClient) : super(const AttendanceState());

  final ApiClient _apiClient;

  Future<void> loadToday() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/attendance/today',
      );
      final data = response.data?['data'] as Map<String, dynamic>? ?? {};
      final raw = data['attendance'] as Map<String, dynamic>?;
      state = state.copyWith(
        todayDateKey: data['dateKey'] as String?,
        todayRecord: raw != null ? AttendanceRecord.fromJson(raw) : null,
        clearTodayRecord: raw == null,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.mapError(e).message,
      );
    }
  }

  Future<bool> checkIn() async {
    if (state.isSubmitting) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/attendance/check-in',
      );
      final raw =
          response.data?['data']?['attendance'] as Map<String, dynamic>?;
      state = state.copyWith(
        todayRecord: raw != null ? AttendanceRecord.fromJson(raw) : null,
        isSubmitting: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ApiClient.mapError(e).message,
      );
      return false;
    }
  }

  Future<bool> checkOut() async {
    if (state.isSubmitting) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/attendance/check-out',
      );
      final raw =
          response.data?['data']?['attendance'] as Map<String, dynamic>?;
      state = state.copyWith(
        todayRecord: raw != null ? AttendanceRecord.fromJson(raw) : null,
        isSubmitting: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ApiClient.mapError(e).message,
      );
      return false;
    }
  }

  Future<void> loadMonth(String month) async {
    state = state.copyWith(
      isLoading: true,
      selectedMonth: month,
      clearError: true,
    );
    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/attendance/my',
        queryParameters: {'month': month},
      );
      final data = response.data?['data'] as Map<String, dynamic>? ?? {};
      final rawList = data['records'] as List<dynamic>? ?? [];
      final rawSummary = data['summary'] as Map<String, dynamic>? ?? {};
      final summary = <String, int>{};
      for (final entry in rawSummary.entries) {
        summary[entry.key] = (entry.value as num?)?.toInt() ?? 0;
      }

      state = state.copyWith(
        monthlyRecords: rawList
            .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
        monthlySummary: summary,
        selectedMonth: data['month'] as String? ?? month,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.mapError(e).message,
      );
    }
  }
}

final StateNotifierProvider<AttendanceNotifier, AttendanceState>
    attendanceProvider =
    StateNotifierProvider<AttendanceNotifier, AttendanceState>(
  (ref) => AttendanceNotifier(ref.watch(apiClientProvider)),
);
