import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  bool get isUnauthorized => statusCode == 401;
  bool get isNetwork => statusCode == null;

  @override
  String toString() => message;

  factory ApiException.from(DioException e) {
    final response = e.response;
    if (response == null) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return ApiException(
            'زمان اتصال به سرور به پایان رسید. دوباره تلاش کن.');
      }
      if (e.type == DioExceptionType.cancel) {
        return ApiException('درخواست لغو شد.');
      }
      return ApiException(
          'اتصال به سرور برقرار نشد. اتصال اینترنت یا آدرس سرور را بررسی کن.');
    }
    final status = response.statusCode;
    var message = 'خطایی رخ داد. لطفاً دوباره تلاش کن.';
    final data = response.data;
    if (data is Map) {
      final detail = data['detail'] ?? data['message'];
      if (detail is String && detail.trim().isNotEmpty) {
        message = detail;
      } else if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] != null) {
          message = first['msg'].toString();
        }
      }
    }
    if (status == 401) message = 'نشست شما منقضی شده است. دوباره وارد شو.';
    if (status == 403) message = 'دسترسی به این بخش مجاز نیست.';
    if (status == 404) message = 'موردی یافت نشد.';
    if (status == 429) {
      message = message == 'خطایی رخ داد. لطفاً دوباره تلاش کن.'
          ? 'تعداد درخواست‌ها زیاد است. کمی بعد دوباره تلاش کن.'
          : message;
    }
    if (status != null && status >= 500) {
      if (message == 'خطایی رخ داد. لطفاً دوباره تلاش کن.') {
        message = 'سرور در حال حاضر پاسخگو نیست. کمی بعد تلاش کن.';
      }
    }
    return ApiException(message,
        statusCode: status,
        code: data is Map ? data['code']?.toString() : null);
  }
}
