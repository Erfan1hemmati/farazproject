import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/utils/persian.dart';

void main() {
  group('Persian numbers', () {
    test('converts latin digits to Persian', () {
      expect(faNum('1403/05/12'), '۱۴۰۳/۰۵/۱۲');
      expect(faNum(42), '۴۲');
      expect(faNum(null), '');
    });

    test('converts Persian and Arabic digits back to latin', () {
      expect(enNum('۰۹۱۲۳۴۵۶۷۸۹'), '09123456789');
      expect(enNum('٠٩١٢'), '0912');
    });

    test('formats thousands with Persian separators', () {
      expect(faThousands(1250000), '۱،۲۵۰،۰۰۰');
    });

    test('normalizes and validates Iranian mobile numbers', () {
      expect(normalizeMobile('+98 912 345 6789'), '09123456789');
      expect(normalizeMobile('۰۹۱۲۳۴۵۶۷۸۹'), '09123456789');
      expect(isValidIranMobile('09123456789'), isTrue);
      expect(isValidIranMobile('0812345678'), isFalse);
    });
  });

  group('Jalali dates', () {
    test('converts Nowruz 2024 correctly', () {
      final j = gregorianToJalali(DateTime(2024, 3, 20));
      expect(j.year, 1403);
      expect(j.month, 1);
      expect(j.day, 1);
    });

    test('formats a Persian date', () {
      expect(jalaliDate(DateTime(2024, 3, 20)), contains('فروردین'));
      expect(jalaliDate(DateTime(2024, 3, 20)), contains('۱۴۰۳'));
    });
  });

  group('Human readable helpers', () {
    test('duration formatting', () {
      expect(durationFa(45), '۴۵ دقیقه');
      expect(durationFa(90), '۱ ساعت و ۳۰ دقیقه');
    });

    test('relative time is non-empty', () {
      expect(relativeFa(DateTime.now().subtract(const Duration(minutes: 5))),
          isNotEmpty);
    });
  });
}
