import 'package:flutter/material.dart';

/// Semantic color extension for consistent status indication across the app.
///
/// Color semantics:
/// - [success] (green): Everything is fine, good status, success
/// - [warning] (amber/orange): Caution, moderate issues, needs attention
/// - [critical] (red): Critical failure, security risk, fatal error
/// - [info] (blue): Neutral, informational, active state
extension SemanticColorScheme on ColorScheme {
  /// Green - success, good status, everything is fine
  Color get success => Colors.green;

  /// Amber/Orange - warning, caution, moderate issues
  Color get warning => Colors.amber;

  /// Red - critical failure, security risk, fatal error (alias for error)
  Color get critical => error;

  /// Blue - informational, neutral, active state (alias for primary)
  Color get info => primary;
}

/// The app theme from the appearance settings.
///
/// [amoled] replaces the dark surfaces with pure black; [highContrast] raises
/// the contrast of text, outlines and the critical color; [compact] switches
/// Material controls to the denser visual density.
ThemeData createSemanticTheme(
  bool isDark, {
  bool amoled = false,
  bool highContrast = false,
  bool compact = false,
}) {
  final dark = isDark || amoled;
  final baseTheme = dark ? ThemeData.dark() : ThemeData.light();

  var scheme = baseTheme.colorScheme.copyWith(
    error: dark
        ? (highContrast ? const Color(0xFFFF8A80) : const Color(0xFFFF6B6B))
        : (highContrast ? const Color(0xFFB3261E) : const Color(0xFFD93025)),
  );

  if (highContrast) {
    scheme = scheme.copyWith(
      onSurface: dark ? Colors.white : Colors.black,
      onSurfaceVariant:
          dark ? const Color(0xFFE6E1E5) : const Color(0xFF1D1B20),
      outline: dark ? const Color(0xFFD0CAD8) : const Color(0xFF33303A),
      outlineVariant: dark ? const Color(0xFFB0A9B7) : const Color(0xFF55505C),
    );
  }

  if (amoled) {
    scheme = scheme.copyWith(
      surface: Colors.black,
      surfaceDim: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: const Color(0xFF0A0A0A),
      surfaceContainer: const Color(0xFF101010),
      surfaceContainerHigh: const Color(0xFF181818),
      surfaceContainerHighest: const Color(0xFF222222),
      // An elevation tint would lift the surfaces off black.
      surfaceTint: Colors.transparent,
    );
  }

  final theme = baseTheme.copyWith(
    colorScheme: scheme,
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
  );

  if (!amoled) return theme;
  return theme.copyWith(
    scaffoldBackgroundColor: Colors.black,
    canvasColor: Colors.black,
  );
}
