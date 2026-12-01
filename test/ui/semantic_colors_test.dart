import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/ui/semantic_colors.dart';

void main() {
  group('createSemanticTheme', () {
    test('keeps the documented semantic colors', () {
      final scheme = createSemanticTheme(false).colorScheme;

      expect(scheme.success, Colors.green);
      expect(scheme.warning, Colors.amber);
      expect(scheme.critical, scheme.error);
      expect(scheme.info, scheme.primary);
    });

    test('uses the standard density unless compact mode is on', () {
      expect(createSemanticTheme(false).visualDensity, VisualDensity.standard);
      expect(
        createSemanticTheme(false, compact: true).visualDensity,
        VisualDensity.compact,
      );
    });

    test('AMOLED paints black surfaces even when asked for a light base', () {
      final theme = createSemanticTheme(false, amoled: true);

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, Colors.black);
      expect(theme.canvasColor, Colors.black);
      expect(theme.colorScheme.surface, Colors.black);
      expect(theme.colorScheme.surfaceContainerLowest, Colors.black);
      // An elevation tint would lift the surfaces off black.
      expect(theme.colorScheme.surfaceTint, Colors.transparent);
    });

    test('high contrast strengthens text, outlines and the critical color', () {
      final normal = createSemanticTheme(true).colorScheme;
      final high = createSemanticTheme(true, highContrast: true).colorScheme;

      expect(high.onSurface, Colors.white);
      expect(high.outline, isNot(normal.outline));
      expect(high.error, isNot(normal.error));

      final light = createSemanticTheme(false, highContrast: true).colorScheme;
      expect(light.onSurface, Colors.black);
      expect(
          light.outline, isNot(createSemanticTheme(false).colorScheme.outline));
    });
  });
}
