import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required SecureStorageService storage,
    void Function()? onUnauthorized,
  })  : _storage = storage,
        _onUnauthorized = onUnauthorized {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 45),
        headers: {'Accept': 'application/json'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final isLoginRequest =
              error.requestOptions.path.contains('/api/auth/driver-login');
          if (status == 401 && !isLoginRequest) {
            await _storage.clearToken();
            _onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final SecureStorageService _storage;
  final void Function()? _onUnauthorized;
  late final Dio _dio;

  Dio get dio => _dio;

  static ApiException mapError(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final responseData = error.response?.data;
      if (responseData is Map<String, dynamic>) {
        final errObj = responseData['error'];
        if (errObj is Map<String, dynamic>) {
          final message = errObj['message']?.toString();
          final code = errObj['code']?.toString();
          if (message != null && message.isNotEmpty) {
            return ApiException(
              message,
              statusCode: error.response?.statusCode,
              code: code,
            );
          }
        }
      }

      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return ApiException(
            'The server took too long to respond. Please check your connection and try again.',
            code: 'TIMEOUT',
          );
        case DioExceptionType.connectionError:
          return ApiException(
            'No internet connection or server unreachable. Please try again.',
            code: 'NETWORK_ERROR',
          );
        default:
          final status = error.response?.statusCode;
          if (status != null && status >= 500) {
            return ApiException(
              'Server is temporarily unavailable. Please try again shortly.',
              statusCode: status,
              code: 'SERVER_ERROR',
            );
          }
          return ApiException(
            'Request failed. Please try again.',
            statusCode: status,
          );
      }
    }
    return ApiException('An unexpected error occurred. Please try again.');
  }
}
