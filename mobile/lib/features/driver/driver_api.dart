import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import 'driver_models.dart';

class DriverApiException implements Exception {
  const DriverApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class DriverLoginResult {
  const DriverLoginResult({required this.token, required this.profile});
  final String token;
  final DriverProfile profile;
}

class DriverApi {
  DriverApi()
      : _dio = Dio(
          BaseOptions(
            baseUrl: AppConfig.effectiveApiBaseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            sendTimeout: const Duration(seconds: 20),
          ),
        );

  final Dio _dio;
  String? _token;

  void setToken(String? token) => _token = token;

  Options get _options => Options(headers: {
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      });

  Future<DriverLoginResult> login(String code, String password) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/driver/login',
        data: {'driver_code': code, 'password': password},
        options: _options,
      );
      final data = response.data ?? const {};
      final token = data['access_token']?.toString() ?? '';
      final profile = DriverProfile.fromJson(
        Map<String, dynamic>.from(data['driver'] as Map? ?? const {}),
      );
      return DriverLoginResult(token: token, profile: profile);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<DriverProfile> me() async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/driver/me', options: _options);
      return DriverProfile.fromJson(response.data ?? const {});
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<void> startTracking() async {
    try {
      await _dio
          .post('/driver/tracking/start', options: _options, data: const {});
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<void> stopTracking() async {
    try {
      await _dio
          .post('/driver/tracking/stop', options: _options, data: const {});
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Map<String, dynamic>> sendLocation(
      Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/driver/locations',
        data: payload,
        options: _options,
      );
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  DriverApiException _error(DioException error) {
    final response = error.response;
    final data = response?.data;
    String message = 'ارتباط با سرور برقرار نشد.';
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) message = detail;
    } else if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      message = 'زمان ارتباط با سرور به پایان رسید.';
    }
    return DriverApiException(message, statusCode: response?.statusCode);
  }
}
