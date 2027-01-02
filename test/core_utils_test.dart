import 'package:archnova_3d/core/utils/formatters.dart';
import 'package:archnova_3d/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Formatters', () {
    test('groups thousands', () {
      expect(Formatters.grouped(2487), '2,487');
      expect(Formatters.grouped(6142), '6,142');
      expect(Formatters.grouped(999), '999');
      expect(Formatters.grouped(1250.5, decimals: 1), '1,250.5');
    });

    test('formats land area with hectares above 10,000 m²', () {
      expect(Formatters.area(600), '600 m²');
      expect(Formatters.area(1440.5), '1,440.5 m²');
      expect(Formatters.area(25000), '2.50 ha');
    });

    test('describes relative time', () {
      final DateTime now = DateTime(2026, 1, 10, 12);
      expect(
        Formatters.relativeTime(
          now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        '5 min ago',
      );
      expect(
        Formatters.relativeTime(
          now.subtract(const Duration(days: 1)),
          now: now,
        ),
        'yesterday',
      );
    });
  });

  group('Validators', () {
    test('accepts a valid email', () {
      expect(Validators.email('ava@studio.co'), isNull);
    });

    test('rejects malformed emails', () {
      expect(Validators.email('ava'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });

    test('requires 6+ character passwords', () {
      expect(Validators.password('12345'), isNotNull);
      expect(Validators.password('123456'), isNull);
    });

    test('validates positive plot dimensions', () {
      expect(Validators.positiveNumber('20', label: 'Width'), isNull);
      expect(Validators.positiveNumber('0', label: 'Width'), isNotNull);
      expect(Validators.positiveNumber('abc', label: 'Width'), isNotNull);
    });
  });
}
