import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/helper/dark_theme_preference.dart';
import 'package:vernet/providers/dark_theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DarkThemePreference', () {
    late DarkThemePreference preference;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      preference = DarkThemePreference();
    });

    test('returns system theme when nothing stored', () async {
      final theme = await preference.getTheme();
      expect(theme, ThemePreference.system);
    });

    test('persists and returns dark theme', () async {
      await preference.setDarkTheme(ThemePreference.dark);
      final theme = await preference.getTheme();
      expect(theme, ThemePreference.dark);
    });

    test('persists and returns light theme', () async {
      await preference.setDarkTheme(ThemePreference.light);
      final theme = await preference.getTheme();
      expect(theme, ThemePreference.light);
    });

    test('persists and returns the AMOLED theme', () async {
      await preference.setDarkTheme(ThemePreference.amoled);
      final theme = await preference.getTheme();
      expect(theme, ThemePreference.amoled);
    });

    test('uses the standard font size when nothing stored', () async {
      expect(await preference.getFontSize(), FontSizePreference.standard);
    });

    test('persists and returns the font size', () async {
      await preference.setFontSize(FontSizePreference.large);
      expect(await preference.getFontSize(), FontSizePreference.large);
    });

    test('compact mode is off until stored', () async {
      expect(await preference.getCompactMode(), isFalse);
      await preference.setCompactMode(true);
      expect(await preference.getCompactMode(), isTrue);
    });

    test('high contrast is off until stored', () async {
      expect(await preference.getHighContrast(), isFalse);
      await preference.setHighContrast(true);
      expect(await preference.getHighContrast(), isTrue);
    });
  });
}
