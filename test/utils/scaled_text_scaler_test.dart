import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/utils/scaled_text_scaler.dart';

void main() {
  test('multiplies the platform scaler instead of replacing it', () {
    const platform = TextScaler.linear(1.5);
    const scaler = ScaledTextScaler(platform, 1.2);

    // Both the platform accessibility scale and the in-app preference apply.
    expect(scaler.scale(20), closeTo(36, 0.001));
  });

  test('leaves text alone when the platform does not scale', () {
    const scaler = ScaledTextScaler(TextScaler.noScaling, 0.9);

    expect(scaler.scale(10), closeTo(9, 0.001));
  });

  test('scalers that produce the same result compare equal', () {
    const a = ScaledTextScaler(TextScaler.noScaling, 1.2);
    const b = ScaledTextScaler(TextScaler.noScaling, 1.2);
    const c = ScaledTextScaler(TextScaler.noScaling, 1.0);

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
    expect(a, isNot(const ScaledTextScaler(TextScaler.linear(1.1), 1.2)));
  });
}
