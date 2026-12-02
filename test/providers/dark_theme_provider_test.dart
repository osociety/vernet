import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/providers/dark_theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DarkThemeProvider', () {
    late DarkThemeProvider provider;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = DarkThemeProvider();
    });

    test('default themePref is system', () {
      expect(provider.themePref, ThemePreference.system);
    });

    test('setting themePref to dark notifies listeners and darkTheme is true',
        () {
      int notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      provider.themePref = ThemePreference.dark;

      expect(provider.themePref, ThemePreference.dark);
      expect(provider.darkTheme, isTrue);
      expect(notifyCount, 1);
    });

    test('setting themePref to light leads to darkTheme false', () {
      provider.themePref = ThemePreference.light;

      // Regardless of system brightness, explicit light should be false.
      expect(provider.darkTheme, isFalse);
    });

    test('system theme uses platform brightness', () {
      // Force system mode
      provider.themePref = ThemePreference.system;

      final brightness =
          SchedulerBinding.instance.platformDispatcher.platformBrightness;

      expect(provider.darkTheme, brightness == Brightness.dark);
    });

    test('AMOLED is a dark theme that reports its own flag', () {
      provider.themePref = ThemePreference.amoled;

      expect(provider.darkTheme, isTrue);
      expect(provider.amoled, isTrue);

      provider.themePref = ThemePreference.dark;

      expect(provider.amoled, isFalse);
    });

    test('appearance defaults stay at the least surprising values', () {
      expect(provider.fontSize, FontSizePreference.standard);
      expect(provider.fontSize.scale, 1.0);
      expect(provider.compactMode, isFalse);
      expect(provider.highContrast, isFalse);
    });

    test('font size, compact mode and high contrast notify once each', () {
      int notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      provider.fontSize = FontSizePreference.large;
      provider.compactMode = true;
      provider.highContrast = true;

      expect(provider.fontSize, FontSizePreference.large);
      expect(provider.compactMode, isTrue);
      expect(provider.highContrast, isTrue);
      expect(notifyCount, 3);
    });

    test('loadPreferences restores every stored value in one notification',
        () async {
      SharedPreferences.setMockInitialValues({
        'THEMESTATUS_NEW': 'amoled',
        'FONTSTATUS': 'large',
        'COMPACTMODESTATUS': true,
        'HIGHCONTRASTSTATUS': true,
      });

      int notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      await provider.loadPreferences();

      expect(provider.themePref, ThemePreference.amoled);
      expect(provider.fontSize, FontSizePreference.large);
      expect(provider.compactMode, isTrue);
      expect(provider.highContrast, isTrue);
      expect(notifyCount, 1);
    });
  });
}
