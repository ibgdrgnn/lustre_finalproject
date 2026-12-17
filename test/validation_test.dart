import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/validation.dart';

void main() {
  test('Customer credentials and names reject incomplete entries', () {
    expect(InputCheck.email(' sam+shop@example.com '), isTrue);
    for (final s in [
      'a@',
      '..@sample.com',
      'a b@example.com',
      'sam@a..com',
      '@test.com',
    ]) {
      expect(InputCheck.email(s), isFalse);
    }
    expect(InputCheck.name('María Dela Cruz'), isNull);
    expect(InputCheck.name('   '), isNotNull);
    expect(InputCheck.name('1234'), isNotNull);
    expect(InputCheck.name('', optional: true), isNull);
  });
  test('Shop settings and product prices reject invalid numbers', () {
    for (final s in ['-5', 'NaN', 'Infinity', '1e4', '1.123', '0', '']) {
      expect(InputCheck.price(s), isNotNull);
    }
    expect(InputCheck.price('19.99'), isNull);
    expect(InputCheck.money('0', allowZero: true), isTrue);
    expect(InputCheck.contact('+63 968 408 9905'), isTrue);
    expect(InputCheck.contact('123abc'), isFalse);
  });
  test(
    'Address validation accepts numeric barangays and checks ZIP format',
    () {
      expect(InputCheck.address('barangay', '23'), isNull);
      expect(InputCheck.address('city', '123'), isNotNull);
      expect(InputCheck.address('landmark', ''), isNull);
      expect(InputCheck.address('street', '---'), isNotNull);
      for (final s in ['123', '80000', '800a', '0000']) {
        expect(InputCheck.address('zip', s), isNotNull);
      }
      expect(InputCheck.address('zip', '8000'), isNull);
    },
  );
}
