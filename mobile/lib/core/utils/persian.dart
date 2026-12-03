/// Persian text/number helpers (no codegen, no external locale data needed).
const _en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
const _fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

String faNum(Object? value) {
  if (value == null) return '';
  var s = value.toString();
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_en[i], _fa[i]);
  }
  return s;
}

String enNum(String value) {
  var s = value;
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_fa[i], _en[i]);
  }
  // Arabic-Indic digits
  const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(ar[i], _en[i]);
  }
  return s;
}

String faThousands(num value) {
  final s = value.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('،');
    b.write(s[i]);
  }
  return faNum(b.toString());
}

String normalizeMobile(String input) {
  var s = enNum(input).replaceAll(RegExp(r'[\s\-()]'), '');
  if (s.startsWith('+98')) s = '0${s.substring(3)}';
  if (s.startsWith('0098')) s = '0${s.substring(4)}';
  if (s.startsWith('98') && s.length == 12) s = '0${s.substring(2)}';
  if (!s.startsWith('0') && s.length == 10) s = '0$s';
  return s;
}

bool isValidIranMobile(String input) {
  final s = normalizeMobile(input);
  return RegExp(r'^09\d{9}$').hasMatch(s);
}

const persianMonths = [
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'تیر',
  'مرداد',
  'شهریور',
  'مهر',
  'آبان',
  'آذر',
  'دی',
  'بهمن',
  'اسفند',
];

const persianWeekdays = [
  'دوشنبه',
  'سه‌شنبه',
  'چهارشنبه',
  'پنجشنبه',
  'جمعه',
  'شنبه',
  'یکشنبه',
];

class JalaliDate {
  const JalaliDate(this.year, this.month, this.day);
  final int year;
  final int month;
  final int day;
}

JalaliDate gregorianToJalali(DateTime date) {
  final gy = date.year;
  final gm = date.month;
  final gd = date.day;
  const gDaysInMonth = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  var gy2 = gm > 2 ? gy + 1 : gy;
  var days = 355666 +
      (365 * gy) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) +
      gd +
      gDaysInMonth[gm - 1];
  var jy = -1595 + (33 * (days ~/ 12053));
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  var jm = 0;
  var jd = 0;
  if (days < 186) {
    jm = 1 + (days ~/ 31);
    jd = 1 + (days % 31);
  } else {
    jm = 7 + ((days - 186) ~/ 30);
    jd = 1 + ((days - 186) % 30);
  }
  return JalaliDate(jy, jm, jd);
}

String jalaliDate(DateTime? date,
    {bool withWeekday = false, bool withYear = true}) {
  if (date == null) return '';
  final j = gregorianToJalali(date.toLocal());
  final wd = persianWeekdays[date.toLocal().weekday - 1];
  final month = persianMonths[j.month - 1];
  final base = withYear
      ? '${faNum(j.day)} $month ${faNum(j.year)}'
      : '${faNum(j.day)} $month';
  return withWeekday ? '$wd، $base' : base;
}

String jalaliDateShort(DateTime? date) {
  if (date == null) return '';
  final j = gregorianToJalali(date.toLocal());
  return '${faNum(j.year)}/${faNum(j.month.toString().padLeft(2, '0'))}/${faNum(j.day.toString().padLeft(2, '0'))}';
}

String jalaliDateTime(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  final hour = faNum(local.hour.toString().padLeft(2, '0'));
  final minute = faNum(local.minute.toString().padLeft(2, '0'));
  return '${jalaliDate(local)} • $hour:$minute';
}

String relativeFa(DateTime? date) {
  if (date == null) return '';
  final now = DateTime.now();
  final diff = now.difference(date.toLocal());
  if (diff.isNegative) {
    final future = -diff;
    if (future.inDays == 0) return 'امروز';
    if (future.inDays == 1) return 'فردا';
    if (future.inDays < 30) return '${faNum(future.inDays)} روز آینده';
    if (future.inDays < 365) return '${faNum(future.inDays ~/ 30)} ماه آینده';
    return '${faNum(future.inDays ~/ 365)} سال آینده';
  }
  if (diff.inMinutes < 1) return 'همین حالا';
  if (diff.inMinutes < 60) return '${faNum(diff.inMinutes)} دقیقه پیش';
  if (diff.inHours < 24) return '${faNum(diff.inHours)} ساعت پیش';
  if (diff.inDays < 7) return '${faNum(diff.inDays)} روز پیش';
  if (diff.inDays < 30) return '${faNum(diff.inDays ~/ 7)} هفته پیش';
  if (diff.inDays < 365) return '${faNum(diff.inDays ~/ 30)} ماه پیش';
  return '${faNum(diff.inDays ~/ 365)} سال پیش';
}

String readingTime(int minutes) => '${faNum(minutes)} دقیقه مطالعه';

String durationFa(int minutes) {
  if (minutes < 60) return '${faNum(minutes)} دقیقه';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '${faNum(h)} ساعت' : '${faNum(h)} ساعت و ${faNum(m)} دقیقه';
}

String countdownFa(DateTime deadline) {
  final diff = deadline.difference(DateTime.now());
  if (diff.isNegative) return 'پایان یافته';
  final d = diff.inDays;
  final h = diff.inHours % 24;
  if (d > 0) return '${faNum(d)} روز مانده';
  if (h > 0) return '${faNum(h)} ساعت مانده';
  return '${faNum(diff.inMinutes)} دقیقه مانده';
}

String initials(String first, String last) {
  final a = first.trim().isEmpty ? '' : first.trim()[0];
  final b = last.trim().isEmpty ? '' : last.trim()[0];
  return '$a$b';
}
