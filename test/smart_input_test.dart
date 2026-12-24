import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/shared/input/smart_input.dart';

void main() {
  test('Pakistani numbers in any shape become 03XXXXXXXXX', () {
    for (final v in ['03001234567', '3001234567', '923001234567', '+92 300 1234567', '0092-300-1234567', '۰۳۰۰۱۲۳۴۵۶۷']) {
      expect(normalizePhone(v), '03001234567', reason: v);
    }
  });
  test('numbers abroad keep their country code', () {
    expect(normalizePhone('+44 7700 900123'), '+447700900123');
    expect(normalizePhone('00971501234567'), '+971501234567');
  });
  test('wrong numbers are refused', () {
    for (final v in ['abc', '0300123', '9212345', '']) {
      expect(normalizePhone(v), isNull, reason: v);
    }
  });
  test('CNIC is shaped 5-7-1', () {
    expect(normalizeCnic('3520212345671'), '35202-1234567-1');
    expect(normalizeCnic('35202-1234567'), isNull);
  });
  test('names are tidied', () {
    expect(cleanName('  muhammad   ALI '), 'Muhammad Ali');
  });
}
