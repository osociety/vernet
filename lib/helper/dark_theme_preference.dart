import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/providers/dark_theme_provider.dart';

class DarkThemePreference {
  static const themeStatus = 'THEMESTATUS_NEW';
  static const fontStatus = 'FONTSTATUS';
  static const compactModeStatus = 'COMPACTMODESTATUS';
  static const highContrastStatus = 'HIGHCONTRASTSTATUS';

  Future<void> setDarkTheme(ThemePreference value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString(themeStatus, value.name);
  }

  Future<ThemePreference> getTheme() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return ThemePreference.values.firstWhere(
      (element) => element.name == prefs.getString(themeStatus),
      orElse: () => ThemePreference.system,
    );
  }

  Future<void> setFontSize(FontSizePreference value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString(fontStatus, value.name);
  }

  Future<FontSizePreference> getFontSize() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return FontSizePreference.values.firstWhere(
      (element) => element.name == prefs.getString(fontStatus),
      orElse: () => FontSizePreference.standard,
    );
  }

  Future<void> setCompactMode(bool value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool(compactModeStatus, value);
  }

  Future<bool> getCompactMode() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(compactModeStatus) ?? false;
  }

  Future<void> setHighContrast(bool value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool(highContrastStatus, value);
  }

  Future<bool> getHighContrast() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(highContrastStatus) ?? false;
  }
}
