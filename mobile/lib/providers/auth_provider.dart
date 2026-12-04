import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_storage_service.dart';
import '../models/driver.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.driver,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final Driver? driver;
  final bool isLoading;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    Driver? driver,
    bool clearDriver = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      driver: clearDriver ? null : (driver ?? this.driver),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(
    storage: storage,
    onUnauthorized: () {
      ref.read(authProvider.notifier).handleSessionExpired();
    },
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._apiClient, this._storage)
      : super(const AuthState(status: AuthStatus.unknown));

  final ApiClient _apiClient;
  final SecureStorageService _storage;

  Future<void> checkSession() async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    try {
      final response =
          await _apiClient.dio.get<Map<String, dynamic>>('/api/auth/me');
      final data = response.data?['data'] as Map<String, dynamic>?;
      final driverJson = data?['driver'] as Map<String, dynamic>?;
      if (driverJson == null) {
        await _storage.clearToken();
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }

      state = AuthState(
        status: AuthStatus.authenticated,
        driver: Driver.fromJson(driverJson),
      );
    } catch (_) {
      await _storage.clearToken();
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login({required String driverId, required String pin}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/auth/driver-login',
        data: {
          'driverId': driverId.trim().toUpperCase(),
          'pin': pin,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      final token = data?['token'] as String?;
      final driverJson = data?['driver'] as Map<String, dynamic>?;

      if (token == null || driverJson == null) {
        throw ApiException('Invalid server response during login.');
      }

      await _storage.saveToken(token);
      state = AuthState(
        status: AuthStatus.authenticated,
        driver: Driver.fromJson(driverJson),
      );
      return true;
    } catch (e) {
      final mapped = ApiClient.mapError(e);
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        errorMessage: mapped.message,
      );
      return false;
    }
  }

  Future<bool> signUp({
    required String driverId,
    required String name,
    required String pin,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/auth/driver-signup',
        data: {
          'driverId': driverId.trim().toUpperCase(),
          'name': name.trim(),
          'pin': pin,
        },
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      final token = data?['token'] as String?;
      final driverJson = data?['driver'] as Map<String, dynamic>?;

      if (token == null || driverJson == null) {
        throw ApiException('Invalid server response during sign up.');
      }

      await _storage.saveToken(token);
      state = AuthState(
        status: AuthStatus.authenticated,
        driver: Driver.fromJson(driverJson),
      );
      return true;
    } catch (e) {
      final mapped = ApiClient.mapError(e);
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        errorMessage: mapped.message,
      );
      return false;
    }
  }

  Future<void> logout() async {
    await _storage.clearToken();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void handleSessionExpired() {
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      errorMessage: 'Your session expired. Please log in again.',
    );
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final StateNotifierProvider<AuthNotifier, AuthState> authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    ref.watch(apiClientProvider),
    ref.watch(secureStorageProvider),
  );
});
