import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/local_store.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient(this.tokens) {
    final base = BaseOptions(
      baseUrl: AppConfig.effectiveApiBaseUrl,
      connectTimeout: const Duration(seconds: 18),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    );
    _dio = Dio(base);
    _refreshDio = Dio(base);
    _dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokens.accessToken;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final req = error.requestOptions;
          final isAuthPath = req.path.contains('/auth/');
          if (error.response?.statusCode == 401 &&
              !isAuthPath &&
              req.extra['retried'] != true) {
            final ok = await _refreshSession();
            if (ok) {
              try {
                final retried = await _dio.fetch(
                  req.copyWith(extra: {...req.extra, 'retried': true}),
                );
                return handler.resolve(retried);
              } catch (e) {
                if (e is DioException) return handler.next(e);
              }
            }
            onAuthExpired?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final TokenStore tokens;
  late final Dio _dio;
  late final Dio _refreshDio;
  Future<bool>? _refreshFuture;
  VoidCallback? onAuthExpired;
  void Function(String accessToken, String refreshToken)? onTokensUpdated;

  Future<bool> _refreshSession() {
    final existing = _refreshFuture;
    if (existing != null) return existing;
    final future = _doRefresh();
    _refreshFuture = future;
    future.whenComplete(() => _refreshFuture = null);
    return future;
  }

  Future<bool> _doRefresh() async {
    final refresh = tokens.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final res = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refresh},
      );
      final data = res.data ?? const {};
      final access = data['access_token']?.toString();
      final newRefresh = data['refresh_token']?.toString() ?? refresh;
      if (access == null || access.isEmpty) return false;
      await tokens.save(access, newRefresh);
      onTokensUpdated?.call(access, newRefresh);
      return true;
    } catch (e) {
      debugPrint('refresh failed: $e');
      return false;
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.get(path, queryParameters: query);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Map<String, dynamic>> getMap(String path,
      {Map<String, dynamic>? query}) async {
    final data = await get(path, query: query);
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }

  Future<dynamic> post(String path,
      {Object? data, Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.post(path, data: data, queryParameters: query);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<dynamic> patch(String path, {Object? data}) async {
    try {
      final res = await _dio.patch(path, data: data);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      final res = await _dio.delete(path);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Map<String, dynamic>> upload(
    String path, {
    required Uint8List bytes,
    required String filename,
    String field = 'file',
    Map<String, dynamic>? fields,
  }) async {
    try {
      final form = FormData();
      fields?.forEach((k, v) => form.fields.add(MapEntry(k, v.toString())));
      form.files.add(
        MapEntry(field, MultipartFile.fromBytes(bytes, filename: filename)),
      );
      final res = await _dio.post(path, data: form);
      final data = res.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return const {};
    } on DioException catch (e) {
      throw ApiException.from(e);
    }
  }

  Dio get raw => _dio;
}
