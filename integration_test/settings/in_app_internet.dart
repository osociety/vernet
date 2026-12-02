import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:network_tools_flutter/network_tools_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/database_service.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/helper/app_settings.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/main.dart';
import 'package:vernet/pages/settings_category_page.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/values/build_flavor.dart';
import 'package:vernet/values/globals.dart' as globals;
import 'package:vernet/values/keys.dart';

import 'test_utils.dart';

void main() {
  globals.testingActive = true;
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    globals.testingActive = true;
    NotificationService.skipPermissionRequests = true;
    if (!getIt.isRegistered<DatabaseService<AppDatabase>>()) {
      configureDependencies(Env.test);
      final appDocDirectory = await getApplicationDocumentsDirectory();
      await configureNetworkToolsFlutter(appDocDirectory.path);
    }
  });

  setUp(() {
    globals.testingActive = true;
    NotificationService.skipPermissionRequests = true;
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTesting();
    TestUtils.configureAndroidChannelMocks();
  });

  tearDown(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTesting();
  });

  group('In App Internet Test', () {
    testWidgets('test', (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.tapSettingsButton(tester, find);
      await TestUtils.tapSettingsCategory(
        WidgetKey.settingsOnlineFeaturesCategory,
        tester,
        find,
      );

      await TestUtils.tapByWidgetKey(
        WidgetKey.inAppInternetSwitch,
        tester,
        find,
      );

      // The fdroid flavor ships no update check at all, so the tile this step
      // reaches for is never built there. Updates now live with app preferences
      // rather than the online-feature toggle.
      if (kUpdateChecksEnabled) {
        await TestUtils.tapByWidgetKey(
          WidgetKey.settingsCategoryBackButton,
          tester,
          find,
        );
        await TestUtils.tapSettingsCategory(
          WidgetKey.settingsGeneralCategory,
          tester,
          find,
        );
        await TestUtils.waitForWidget(
          tester,
          find.byType(SettingsCategoryPage),
        );
        // The updates tile sits below the appearance rows added for #553, so
        // it is not built yet. scrollUntilVisibleByWidgetKey would fall back to
        // the sidebar's Scrollable on a desktop window and never reach it.
        await TestUtils.revealWithin(
          tester,
          find.byKey(WidgetKey.updateSettingsTile.key),
          within: find.byType(SettingsCategoryPage),
        );

        await TestUtils.tapByWidgetKey(
          WidgetKey.updateSettingsTile,
          tester,
          find,
        );

        await tester.pumpAndSettle();

        // The check itself lives on the updates page now.
        await TestUtils.tapByWidgetKey(
          WidgetKey.checkForUpdatesButton,
          tester,
          find,
        );

        await tester.pumpAndSettle(const Duration(seconds: 3));
      }
    });
  });
}
