import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/utils/localization.dart';

/// The single seam between a raw number and what a user reads. Machine-facing
/// strings take a different path on purpose, so these cases pin the separators
/// and the digit counts the call sites rely on.
void main() {
  group('formatDecimal', () {
    test('uses a point in English and a comma in German', () {
      expect(formatDecimal('en', 250.4), '250.4');
      expect(formatDecimal('de', 250.4), '250,4');
    });

    test('leaves the digits alone, so English text keeps its exact shape', () {
      expect(formatDecimal('en', 1234.5), '1234.5');
      expect(formatDecimal('de', 1234.5), '1234,5');
      expect(formatDecimal('en', 1500.0), '1500.0');
      expect(formatDecimal('de', 1500.0), '1500,0');
    });

    test('keeps the digit count of the call site', () {
      expect(formatDecimal('en', 12.0, fractionDigits: 0), '12');
      expect(formatDecimal('de', 12.6, fractionDigits: 0), '13');
      expect(formatDecimal('en', 12.346, fractionDigits: 2), '12.35');
      expect(formatDecimal('de', 12.346, fractionDigits: 2), '12,35');
      expect(formatDecimal('de', 0.5), '0,5');
    });
  });

  group('formatDecimalRange', () {
    String format(String locale, num value) => formatDecimalRange(
          locale,
          value,
          minFractionDigits: 1,
          maxFractionDigits: 3,
        );

    test('keeps the shown precision without an integral trailing zero fixup',
        () {
      expect(format('en', 10.0), '10.0');
      expect(format('en', 23.432), '23.432');
      expect(format('en', 0.5), '0.5');
    });

    test('localizes the separator and keeps at least one decimal', () {
      expect(format('de', 10.0), '10,0');
      expect(format('de', 23.432), '23,432');
    });

    test('caps the decimals at the maximum', () {
      expect(format('en', 23.43198), '23.432');
    });
  });
}
