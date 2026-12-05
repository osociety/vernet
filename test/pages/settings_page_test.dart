import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/helper/app_settings.dart';
import 'package:vernet/l10n/app_localizations.dart';
import 'package:vernet/pages/donate_page.dart';
import 'package:vernet/pages/onboarding/whats_new_page.dart';
import 'package:vernet/pages/settings_category_page.dart';
import 'package:vernet/pages/settings_page.dart';
import 'package:vernet/pages/updates_page.dart';
import 'package:vernet/providers/dark_theme_provider.dart';
import 'package:vernet/providers/locale_provider.dart';
import 'package:vernet/ui/settings_dialog/theme_dialog.dart';
import 'package:vernet/values/build_flavor.dart';
import 'package:vernet/values/keys.dart';

import '../helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsPage', () {
    test('SettingsPage widget can be instantiated', () {
      const page = SettingsPage();
      expect(page, isA<SettingsPage>());
    });

    test('SettingsPage is a StatefulWidget', () {
      const page = SettingsPage();
      expect(page, isA<StatefulWidget>());
    });

    Future<void> pumpAtWidth(
      WidgetTester tester,
      Size size, {
      Locale? locale,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DarkThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // The language row put an unsized DropdownButton in ListTile.trailing, whose
    // intrinsic width plus content padding filled a phone-width tile (#675).
    testWidgets('lays out the language row at phone width', (tester) async {
      const phone = Size(390, 844);
      await pumpAtWidth(tester, phone);
      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DropdownButton<Locale?>), findsOneWidget);
      expect(
        tester.getRect(find.byType(DropdownButton<Locale?>)).right,
        lessThanOrEqualTo(phone.width),
      );
    });

    testWidgets('lays out at phone width in German, where names are longer',
        (tester) async {
      await pumpAtWidth(tester, const Size(390, 844),
          locale: const Locale('de'));
      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('opens a category and edits a feature setting', (tester) async {
      await pumpAtWidth(tester, const Size(800, 900));

      expect(find.text(l10nEn().settingsGeneral), findsOneWidget);
      expect(find.text(l10nEn().settingsNetwork), findsOneWidget);
      expect(find.text(l10nEn().settingsFeatures), findsOneWidget);
      expect(find.text(l10nEn().settingsAdvanced), findsOneWidget);
      expect(find.text(l10nEn().settingsGeneralDesc), findsOneWidget);
      expect(find.text(l10nEn().settingsNetworkDesc), findsOneWidget);
      expect(find.text(l10nEn().settingsFeaturesDesc), findsOneWidget);
      expect(find.text(l10nEn().settingsAdvancedDesc), findsOneWidget);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
      expect(find.byIcon(Icons.router_outlined), findsOneWidget);
      expect(find.byIcon(Icons.cloud_outlined), findsOneWidget);
      expect(find.byIcon(Icons.build_outlined), findsOneWidget);
      expect(find.byKey(WidgetKey.pingCountTile.key), findsNothing);
      expect(find.byKey(WidgetKey.customSubnetTile.key), findsNothing);

      final settingsRoute = ModalRoute.of(
        tester.element(find.byType(SettingsPage)),
      );
      await tester.tap(find.byKey(WidgetKey.settingsAdvancedCategory.key));
      await tester.pumpAndSettle();

      expect(find.text(l10nEn().settingsAdvanced), findsOneWidget);
      expect(find.byKey(WidgetKey.pingCountTile.key), findsOneWidget);
      expect(find.byKey(WidgetKey.customSubnetTile.key), findsOneWidget);
      expect(
        ModalRoute.of(tester.element(find.byType(SettingsCategoryPage))),
        same(settingsRoute),
      );

      await tester.tap(find.byKey(WidgetKey.pingCountTile.key));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(WidgetKey.settingsTextField.key),
        '7',
      );
      await tester.tap(find.byKey(WidgetKey.settingsSubmitButton.key));
      await tester.pumpAndSettle();

      expect(AppSettings.instance.pingCount, 7);
      expect(find.text('7'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(
        find.byKey(WidgetKey.settingsGeneralCategory.key),
        findsOneWidget,
      );
      expect(find.byType(SettingsCategoryPage), findsNothing);
    });

    testWidgets('network category edits scan behavior immediately',
        (tester) async {
      await pumpAtWidth(tester, const Size(800, 900));

      await tester.tap(find.byKey(WidgetKey.settingsNetworkCategory.key));
      await tester.pumpAndSettle();

      expect(find.byKey(WidgetKey.scanTimeoutTile.key), findsOneWidget);
      expect(find.byKey(WidgetKey.scanConcurrencyTile.key), findsOneWidget);
      expect(find.byKey(WidgetKey.pingMethodTile.key), findsOneWidget);
      final pingMethodDropdown = tester.widget<DropdownButton<ScanPingMethod>>(
        find.descendant(
          of: find.byKey(WidgetKey.pingMethodTile.key),
          matching: find.byType(DropdownButton<ScanPingMethod>),
        ),
      );
      expect(
        pingMethodDropdown.items!.map((item) => item.value),
        [ScanPingMethod.icmp, ScanPingMethod.tcpFallback],
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(WidgetKey.pingMethodTile.key),
          matching: find.byType(DropdownButton<ScanPingMethod>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10nEn().pingMethodIcmp));
      await tester.pumpAndSettle();
      expect(AppSettings.instance.pingMethod, ScanPingMethod.icmp);
      expect(find.byKey(WidgetKey.mdnsDiscoveryTile.key), findsOneWidget);

      final mdnsSwitch = tester.widget<SwitchListTile>(
        find.byKey(WidgetKey.mdnsDiscoveryTile.key),
      );
      mdnsSwitch.onChanged?.call(false);
      await tester.pumpAndSettle();
      expect(AppSettings.instance.mdnsEnabled, isFalse);
    });

    testWidgets('reset all settings restores every default', (tester) async {
      await pumpAtWidth(tester, const Size(800, 1000));
      final settingsContext = tester.element(find.byType(SettingsPage));
      final theme = Provider.of<DarkThemeProvider>(
        settingsContext,
        listen: false,
      );
      final locale = Provider.of<LocaleProvider>(
        settingsContext,
        listen: false,
      );

      await AppSettings.instance.setFirstSubnet(20);
      await AppSettings.instance.setSocketTimeout(250);
      await AppSettings.instance.setPingCount(9);
      await AppSettings.instance.setInAppInternet(false);
      await AppSettings.instance.setCustomSubnet('10.0.0.1');
      await AppSettings.instance.setScanTimeout(10);
      await AppSettings.instance.setPingMethod(ScanPingMethod.icmp);
      await AppSettings.instance.setMdnsEnabled(false);
      await AppSettings.instance.setAutoTrustNewDevices(true);
      await AppSettings.instance.setNotifyUntrustedDevices(false);
      theme.themePref = ThemePreference.dark;
      theme.fontSize = FontSizePreference.large;
      theme.compactMode = true;
      theme.highContrast = true;
      locale.locale = const Locale('de');
      await tester.pumpAndSettle();

      final resetTile = find.byKey(WidgetKey.resetAllSettingsButton.key);
      await tester.scrollUntilVisible(resetTile, 120);
      await tester.pumpAndSettle();
      await tester.tap(resetTile);
      await tester.pumpAndSettle();

      expect(find.text(l10nEn().resetAllSettingsConfirmTitle), findsOneWidget);
      await tester.tap(
        find.widgetWithText(TextButton, l10nEn().resetAllSettings),
      );
      await tester.pumpAndSettle();

      final settings = AppSettings.instance;
      expect(settings.firstSubnet, 1);
      expect(settings.lastSubnet, 254);
      expect(settings.socketTimeout, 500);
      expect(settings.pingCount, 5);
      expect(settings.inAppInternet, isTrue);
      expect(settings.customSubnet, isEmpty);
      expect(settings.scanTimeout, 2);
      expect(settings.scanConcurrency, AppSettings.recommendedScanConcurrency);
      expect(settings.pingMethod, ScanPingMethod.tcpFallback);
      expect(settings.mdnsEnabled, isTrue);
      expect(settings.autoTrustNewDevices, isFalse);
      expect(settings.notifyUntrustedDevices, isTrue);
      expect(theme.themePref, ThemePreference.system);
      expect(theme.fontSize, FontSizePreference.standard);
      expect(theme.compactMode, isFalse);
      expect(theme.highContrast, isFalse);
      expect(locale.locale, isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('THEMESTATUS_NEW'), 'system');
      expect(prefs.getString('FONTSTATUS'), 'standard');
      expect(prefs.getBool('COMPACTMODESTATUS'), isFalse);
      expect(prefs.getBool('HIGHCONTRASTSTATUS'), isFalse);
    });

    testWidgets('lays out the scan behavior rows at phone width',
        (tester) async {
      const phone = Size(390, 844);
      await pumpAtWidth(tester, phone);

      await tester.tap(find.byKey(WidgetKey.settingsNetworkCategory.key));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final pingMethodTile = find.byKey(WidgetKey.pingMethodTile.key);
      await tester.scrollUntilVisible(pingMethodTile, 120);
      await tester.pumpAndSettle();

      expect(
        tester.getRect(pingMethodTile).right,
        lessThanOrEqualTo(phone.width),
      );
    });

    testWidgets('groups the network category under section headings',
        (tester) async {
      await pumpAtWidth(tester, const Size(800, 1200));

      await tester.tap(find.byKey(WidgetKey.settingsNetworkCategory.key));
      await tester.pumpAndSettle();

      final l10n = l10nEn();
      expect(find.text(l10n.settingsSectionDeviceRange), findsOneWidget);
      expect(find.text(l10n.settingsSectionScanBehavior), findsOneWidget);
      expect(find.text(l10n.settingsSectionDiscovery), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(l10n.settingsSectionDeviceTrust),
        200,
      );
      expect(find.text(l10n.settingsSectionDeviceTrust), findsOneWidget);
      expect(find.byKey(WidgetKey.trustedDevicesTile.key), findsOneWidget);
    });

    testWidgets('groups the other categories under section headings',
        (tester) async {
      await pumpAtWidth(tester, const Size(800, 1200));
      final l10n = l10nEn();
      final back = find.byKey(WidgetKey.settingsCategoryBackButton.key);

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsSectionAppearance), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l10n.settingsSectionAbout),
        200,
      );
      expect(find.text(l10n.settingsSectionAbout), findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(WidgetKey.settingsOnlineFeaturesCategory.key),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsSectionInternetAccess), findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsAdvancedCategory.key));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsSectionPing), findsOneWidget);
      expect(find.text(l10n.settingsSectionNetworkTarget), findsOneWidget);
    });

    // The compact shell already paints an AppBar above this pane, so drawing the
    // inline header as well stacked two headings on Android.
    testWidgets('opens a category as a pushed page at phone width',
        (tester) async {
      await pumpAtWidth(tester, const Size(390, 844));

      final settingsRoute = ModalRoute.of(
        tester.element(find.byType(SettingsPage)),
      );
      await tester.tap(find.byKey(WidgetKey.settingsNetworkCategory.key));
      await tester.pumpAndSettle();

      expect(
        ModalRoute.of(tester.element(find.byType(SettingsCategoryPage))),
        isNot(same(settingsRoute)),
      );
      expect(
        find.byKey(WidgetKey.settingsCategoryBackButton.key),
        findsOneWidget,
      );
      expect(find.text(l10nEn().settingsNetwork), findsOneWidget);

      await tester.tap(find.byKey(WidgetKey.settingsCategoryBackButton.key));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsCategoryPage), findsNothing);
      expect(
        find.byKey(WidgetKey.settingsNetworkCategory.key),
        findsOneWidget,
      );
    });

    testWidgets('choosing a language re-renders the page in it',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();
      final localeProvider = LocaleProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DarkThemeProvider()),
            ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
          ],
          child: Consumer<LocaleProvider>(
            builder: (context, locale, child) => MaterialApp(
              locale: locale.locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const SettingsPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      expect(find.text('Language'), findsOneWidget);
      final dropdown = find.byType(DropdownButton<Locale?>);
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Deutsch'));
      await tester.pumpAndSettle();

      expect(find.text('Sprache'), findsOneWidget);
      expect(find.text('Language'), findsNothing);
      expect(localeProvider.locale, const Locale('de'));
    });

    testWidgets('support tile opens the donation page', (tester) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DarkThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      final tile = find.byKey(WidgetKey.donateSettingsTile.key);
      await tester.scrollUntilVisible(tile, 120);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(DonatePage), findsOneWidget);
    });

    testWidgets('updates tile opens the channel page', (tester) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DarkThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      final tile = find.byKey(WidgetKey.updateSettingsTile.key);
      // The flavored test matrix runs this file per flavor, and the fdroid
      // build ships no update check at all.
      if (!kUpdateChecksEnabled) {
        expect(tile, findsNothing);
        return;
      }

      await tester.scrollUntilVisible(tile, 120);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(UpdatesPage), findsOneWidget);
      // The check itself moved onto the page it opens.
      expect(
        find.byKey(WidgetKey.checkForUpdatesButton.key),
        findsOneWidget,
      );
    });

    testWidgets('theme setting applies the selected preference',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();
      final themeProvider = DarkThemeProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<DarkThemeProvider>.value(
              value: themeProvider,
            ),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(WidgetKey.changeThemeTile.key));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.darkThemeRadioButton.key));
      await tester.pumpAndSettle();
      expect(themeProvider.themePref, ThemePreference.dark);

      await tester.tap(find.byKey(WidgetKey.lightThemeRadioButton.key));
      await tester.pumpAndSettle();
      expect(themeProvider.themePref, ThemePreference.light);

      await tester.tap(find.byKey(WidgetKey.amoledThemeRadioButton.key));
      await tester.pumpAndSettle();
      expect(themeProvider.themePref, ThemePreference.amoled);
      expect(themeProvider.amoled, isTrue);
      expect(themeProvider.darkTheme, isTrue);

      await tester.tap(find.byKey(WidgetKey.systemThemeRadioButton.key));
      await tester.pumpAndSettle();
      expect(themeProvider.themePref, ThemePreference.system);

      Navigator.of(tester.element(find.byType(ThemeDialog))).pop();
      await tester.pumpAndSettle();
      expect(find.text(l10nEn().themeSystem), findsOneWidget);
    });

    testWidgets('font size, compact mode and high contrast apply and persist',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();
      final themeProvider = DarkThemeProvider();

      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<DarkThemeProvider>.value(
              value: themeProvider,
            ),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();

      final fontSizeTile = find.byKey(WidgetKey.fontSizeTile.key);
      await tester.scrollUntilVisible(fontSizeTile, 120);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: fontSizeTile,
          matching: find.byType(DropdownButton<FontSizePreference>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10nEn().fontSizeLarge).last);
      await tester.pumpAndSettle();
      expect(themeProvider.fontSize, FontSizePreference.large);

      final compactSwitch = find.byKey(WidgetKey.compactModeSwitch.key);
      await tester.scrollUntilVisible(compactSwitch, 120);
      await tester.tap(compactSwitch);
      await tester.pumpAndSettle();
      expect(themeProvider.compactMode, isTrue);

      final contrastSwitch = find.byKey(WidgetKey.highContrastSwitch.key);
      await tester.scrollUntilVisible(contrastSwitch, 120);
      await tester.tap(contrastSwitch);
      await tester.pumpAndSettle();
      expect(themeProvider.highContrast, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('FONTSTATUS'), 'large');
      expect(prefs.getBool('COMPACTMODESTATUS'), isTrue);
      expect(prefs.getBool('HIGHCONTRASTSTATUS'), isTrue);
    });

    testWidgets('What’s New tile opens the current release notes',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();
      setupPackageInfoMock();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DarkThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      final tile = find.byKey(WidgetKey.whatsNewSettingsTile.key);
      await tester.scrollUntilVisible(tile, 120);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(WhatsNewDialog), findsOneWidget);
      expect(find.byKey(WidgetKey.whatsNewGotItButton.key), findsOneWidget);
    });

    Future<void> openAboutDialog(
      WidgetTester tester, {
      Size size = const Size(800, 600),
    }) async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTesting();
      setupPackageInfoMock();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DarkThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(WidgetKey.settingsGeneralCategory.key));
      await tester.pumpAndSettle();
      final aboutTile = find.text('About');
      await tester.scrollUntilVisible(aboutTile, 120);
      await tester.ensureVisible(aboutTile);
      await tester.pumpAndSettle();
      await tester.tap(aboutTile);
      await tester.pumpAndSettle();
    }

    // Both About tiles built their URL from a constant naming the
    // maintainer's personal fork, which does not resolve for a reporter
    // who has no access to it (#690).
    testWidgets('report issues tile opens the osociety issues page',
        (tester) async {
      await openAboutDialog(tester);

      await tester.tap(find.text('Report Issues'));
      await tester.pumpAndSettle();

      expect(
        find.text('https://github.com/osociety/vernet/issues'),
        findsOneWidget,
      );
      expect(find.textContaining('git-elliot'), findsNothing);
    });

    testWidgets('source code tile opens the osociety repository',
        (tester) async {
      await openAboutDialog(tester);

      await tester.tap(find.text('Source Code'));
      await tester.pumpAndSettle();

      expect(find.text('https://github.com/osociety/vernet'), findsOneWidget);
      expect(find.textContaining('git-elliot'), findsNothing);
    });

    testWidgets('YouTube community tile opens the channel community tab',
        (tester) async {
      await openAboutDialog(tester);

      await tester.tap(
        find.widgetWithText(ListTile, l10nEn().youtubeCommunityTitle),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('https://www.youtube.com/@vernet-app/community'),
        findsOneWidget,
      );
    });

    testWidgets('About dialog donate tile opens the donation page',
        (tester) async {
      await openAboutDialog(tester);

      await tester.tap(find.widgetWithText(ListTile, l10nEn().donateTitle));
      await tester.pumpAndSettle();

      expect(find.byType(DonatePage), findsOneWidget);
    });

    // The placeholder glyph was a coloured Material icon that looked different
    // from the logo every other surface shows; the mark now comes from the
    // bundled splash asset and is tinted by the active theme. Checked at phone
    // width because the dialog gives the icon no room to spare.
    testWidgets('About dialog carries the theme-tinted Vernet mark',
        (tester) async {
      await openAboutDialog(tester, size: const Size(390, 844));

      expect(find.byIcon(Icons.radar), findsNothing);

      final mark = find.descendant(
        of: find.byType(AboutDialog),
        matching: find.byType(ColorFiltered),
      );
      expect(mark, findsOneWidget);
      expect(
        tester.widget<ColorFiltered>(mark).colorFilter,
        ColorFilter.mode(
          Theme.of(tester.element(mark)).colorScheme.onSurface,
          BlendMode.srcIn,
        ),
      );
      final image = tester.widget<Image>(
        find.descendant(of: mark, matching: find.byType(Image)),
      );
      // AppMark asks for a cacheWidth, so the asset arrives wrapped.
      expect(
        ((image.image as ResizeImage).imageProvider as AssetImage).assetName,
        'assets/splash11/splash_dark/ic_launcher_round.png',
      );
      expect(tester.getSize(mark), const Size(64, 64));
      expect(
        tester.getRect(find.byType(AboutDialog)).right,
        lessThanOrEqualTo(390),
        reason: 'the icon must not push the dialog past the viewport',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
