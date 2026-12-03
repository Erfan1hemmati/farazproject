import 'persian.dart';

class Validators {
  static String? required(String? v, [String label = 'این فیلد']) {
    if (v == null || v.trim().isEmpty) return '$label الزامی است.';
    return null;
  }

  static String? mobile(String? v) {
    if (v == null || v.trim().isEmpty) return 'شماره موبایل را وارد کن.';
    if (!isValidIranMobile(v)) {
      return 'شماره موبایل معتبر نیست (مثال: ۰۹۱۲۳۴۵۶۷۸۹).';
    }
    return null;
  }

  static String? otp(String? v) {
    if (v == null || v.trim().isEmpty) return 'کد تأیید را وارد کن.';
    if (enNum(v).length != 6) return 'کد تأیید باید ۶ رقم باشد.';
    return null;
  }

  static String? name(String? v) {
    if (v == null || v.trim().isEmpty) return 'نام را وارد کن.';
    if (v.trim().length < 2) return 'نام باید حداقل ۲ حرف باشد.';
    return null;
  }

  static String? minLength(String? v, int n, [String label = 'متن']) {
    if (v == null || v.trim().isEmpty) return '$label را وارد کن.';
    if (v.trim().length < n) return '$label باید حداقل ${faNum(n)} حرف باشد.';
    return null;
  }
}
