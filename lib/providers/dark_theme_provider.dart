import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:vernet/helper/dark_theme_preference.dart';

class DarkThemeProvider with ChangeNotifier {
  DarkThemePreference darkThemePreference = DarkThemePreference();
  ThemePreference _darkTheme = ThemePreference.system;
  FontSizePreference _fontSize = FontSizePreference.standard;
  bool _compactMode = false;
  bool _highContrast = false;

  ThemePreference get themePref => _darkTheme;

  set themePref(ThemePreference value) {
    _darkTheme = value;
    darkThemePreference.setDarkTheme(value);
    notifyListeners();
  }

  bool get darkTheme {
    if (themePref == ThemePreference.system) {
      return SchedulerBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return themePref != ThemePreference.light;
  }

  /// Whether the dark theme paints pure black surfaces.
  bool get amoled => themePref == ThemePreference.amoled;

  FontSizePreference get fontSize => _fontSize;

  set fontSize(FontSizePreference value) {
    _fontSize = value;
    darkThemePreference.setFontSize(value);
    notifyListeners();
  }

  bool get compactMode => _compactMode;

  set compactMode(bool value) {
    _compactMode = value;
    darkThemePreference.setCompactMode(value);
    notifyListeners();
  }

  bool get highContrast => _highContrast;

  set highContrast(bool value) {
    _highContrast = value;
    darkThemePreference.setHighContrast(value);
    notifyListeners();
  }

  /// Reads every stored appearance preference once at startup.
  ///
  /// The fields are assigned directly so loading does not write each value
  /// back before the first frame.
  Future<void> loadPreferences() async {
    _darkTheme = await darkThemePreference.getTheme();
    _fontSize = await darkThemePreference.getFontSize();
    _compactMode = await darkThemePreference.getCompactMode();
    _highContrast = await darkThemePreference.getHighContrast();
    notifyListeners();
  }
}

enum ThemePreference { system, dark, light, amoled }

/// The in-app text size, applied on top of the platform accessibility scale.
enum FontSizePreference {
  small(0.9),
  standard(1.0),
  large(1.2);

  const FontSizePreference(this.scale);

  final double scale;
}
