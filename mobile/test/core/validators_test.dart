import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/utils/validators.dart';

void main() {
  group('mobile validation', () {
    test('rejects empty input', () {
      expect(Validators.mobile(''), isNotNull);
    });

    test('rejects malformed numbers', () {
      expect(Validators.mobile('09123'), isNotNull);
      expect(Validators.mobile('12345678901'), isNotNull);
    });

    test('accepts valid Persian and Latin numbers', () {
      expect(Validators.mobile('09123456789'), isNull);
      expect(Validators.mobile('۰۹۱۲۳۴۵۶۷۸۹'), isNull);
    });
  });

  test('name validation requires two characters', () {
    expect(Validators.name('ا'), isNotNull);
    expect(Validators.name('آرمان'), isNull);
  });

  test('minimum length validation', () {
    expect(Validators.minLength('کوتاه', 10), isNotNull);
    expect(
        Validators.minLength('این متن به اندازه کافی طولانی است', 10), isNull);
  });
}
