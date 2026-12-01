import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Scales a [TextScaler] by a fixed factor.
///
/// The app's text-size setting multiplies the platform scaler instead of
/// replacing it, so a device accessibility scale keeps applying on top of the
/// in-app preference.
@immutable
class ScaledTextScaler extends TextScaler {
  const ScaledTextScaler(this.base, this.factor) : assert(factor > 0);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize * factor);

  // An estimate for legacy callers only: the deprecated getter cannot express
  // a nonlinear base scaler, so it reports the factor at the 14px body size.
  @override
  double get textScaleFactor => base.scale(14) / 14 * factor;

  @override
  bool operator ==(Object other) =>
      other is ScaledTextScaler && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);

  @override
  String toString() => 'ScaledTextScaler($base × $factor)';
}
