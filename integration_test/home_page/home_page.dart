import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:network_info_plus_platform_interface/network_info_plus_platform_interface.dart';
import 'package:network_tools_flutter/network_tools_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/database_service.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/main.dart';
import 'package:vernet/pages/home_page.dart';
import 'package:vernet/pages/host_scan_page/host_scan_page.dart';
import 'package:vernet/pages/ping_page/ping_page.dart';
import 'package:vernet/pages/settings_page.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/services/impls/device_scanner_service.dart';
import 'package:vernet/ui/network_troubleshoot_dialog.dart';
import 'package:vernet/values/globals.dart' as globals;
import 'package:vernet/values/keys.dart';

import '../settings/test_utils.dart';

class _FakeScannerService implements DeviceScannerService {
  _FakeScannerService(this.devices);

  final List<DeviceData> devices;
  int startCalls = 0;

  @override
  Stream<DeviceData> startNewScan(
    String subnet,
    String ip,
    String gatewayIp, {
    void Function(double progress)? onProgress,
  }) {
    startCalls++;
    onProgress?.call(100);
    return Stream<DeviceData>.fromIterable(devices);
  }

  @override
  Future<Stream<List<DeviceData>>> getOnGoingScan() async =>
      const Stream<List<DeviceData>>.empty();

  @override
  Future<int> getCurrentDevicesCount() async => devices.length;
}

/// A notification platform that refuses the post, which is what the beta hit
/// when the OS rejected the scan-complete alert. Every other plugin call is
/// unexpected, so it surfaces instead of silently succeeding.
class _RefusingNotificationPlugin implements FlutterLocalNotificationsPlugin {
  int showCalls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #show) {
      showCalls++;
      throw Exception('notification channel unavailable');
    }
    return super.noSuchMethod(invocation);
  }
}

/// Answers the Wi-Fi queries the dashboard needs before it enables its scan
/// button.
///
/// The `dev.fluttercommunity.plus/network_info` mock installed by `setUp` only
/// reaches Android, iOS and macOS: on Linux and Windows network_info_plus
/// registers a pure-Dart implementation that never touches the channel, so a
/// runner without Wi-Fi leaves the button disabled and a tap on it does
/// nothing. Setting the platform instance gives every leg the same state.
class _StubNetworkInfoPlatform extends NetworkInfoPlatform {
  @override
  Future<String?> getWifiIP() async => '192.168.1.10';

  @override
  Future<String?> getWifiBSSID() async => '00:11:22:33:44:55';

  @override
  Future<String?> getWifiName() async => 'Mock WiFi';

  @override
  Future<String?> getWifiGatewayIP() async => '192.168.1.1';

  /// Matches the gateway above so the dashboard keeps the DHCP row hidden; a
  /// test that wants the row re-stubs this with a different host.
  @override
  Future<String?> getWifiDhcpServerIP() async => '192.168.1.1';

  @override
  Future<String?> getWifiSubmask() async => '255.255.255.0';
}

/// Swaps the real scanner for a fake so a test does not depend on the network
/// the runner happens to be on, and restores the original afterwards. A real
/// scan against an unreachable subnet keeps the indeterminate spinner on screen
/// for minutes, which makes pumpAndSettle time out rather than fail loudly.
Future<_FakeScannerService> _installFakeScanner(
    List<DeviceData> devices) async {
  final originalScanner = getIt<DeviceScannerService>();
  final fakeScanner = _FakeScannerService(devices);
  await getIt.unregister<DeviceScannerService>();
  getIt.registerSingleton<DeviceScannerService>(fakeScanner);
  addTearDown(() async {
    await getIt.unregister<DeviceScannerService>();
    getIt.registerSingleton<DeviceScannerService>(originalScanner);
  });
  return fakeScanner;
}

void main() {
  globals.testingActive = true;
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    NotificationService.skipPermissionRequests = true;
    // Only initialize if not already initialized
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
    appSettings.resetForTesting();
    TestUtils.configureAndroidChannelMocks();

    // Mock NetworkInfo
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/network_info'),
      (MethodCall methodCall) async {
        switch (methodCall.method) {
          case 'wifiIPAddress':
            return '192.168.1.10';
          case 'wifiBSSID':
            return '00:11:22:33:44:55';
          case 'wifiName':
            return 'Mock WiFi';
          case 'wifiGatewayAddress':
            return '192.168.1.1';
          case 'wifiDhcpServerAddress':
            return '192.168.1.1';
          default:
            return null;
        }
      },
    );

    // Mock PermissionHandler
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/permissions/methods'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'requestPermissions') {
          final permissions = (methodCall.arguments as List<dynamic>?) ?? [];
          return <int, int>{
            for (final permission in permissions) permission as int: 1,
          };
        }
        if (methodCall.method == 'checkPermissionStatus' ||
            methodCall.method == 'checkServiceStatus') {
          return 1;
        }
        return null;
      },
    );

    // Mock PackageInfo
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/package_info'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'getAll') {
          return <String, dynamic>{
            'appName': 'Vernet',
            'packageName': 'org.fsociety.vernet',
            'version': '1.0.0',
            'buildNumber': '1',
          };
        }
        return null;
      },
    );
  });

  group('HomePage Integration Tests', () {
    testWidgets('HomePage navigation to HostScanPage works', (tester) async {
      await _installFakeScanner(const []);
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      // Tap the scan button
      await TestUtils.tapByWidgetKey(
        WidgetKey.scanForDevicesButton,
        tester,
        find,
      );
      await tester.pumpAndSettle();

      // Verify HostScanPage is displayed
      expect(find.byType(HostScanPage), findsOneWidget);
    });

    testWidgets('scan runs to completion from the dashboard scan button',
        (tester) async {
      final fakeScanner = await _installFakeScanner([
        const DeviceData(
          id: 1,
          internetAddress: '192.168.1.42',
          macAddress: 'AA:BB:CC:DD:EE:FF',
          hostMake: 'Test host',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
          scanId: 0,
        ),
      ]);

      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      // The button sits below the fold on a 411x683 phone viewport and the
      // home page is a ListView, so bring it on screen before tapping.
      final devicesButton = find.byKey(WidgetKey.scanForDevicesButton.key);
      await tester.ensureVisible(devicesButton);
      await tester.pumpAndSettle();

      // Whether the scan waits for the route transition is asserted in
      // test/pages/host_scan_page/host_scan_page_test.dart, where the clock is
      // fake. Here pump() blocks on real platform frames, so how much of the
      // transition fits inside a pump depends on how fast the runner draws.
      await tester.tap(devicesButton);
      await tester.pumpAndSettle();

      expect(find.byType(HostScanPage), findsOneWidget);

      // The page must leave its scanning state, not just persist the results:
      // the stranded screen the beta reported looked identical apart from the
      // header wording and the missing rescan button.
      await TestUtils.waitForAnyWidget(
        tester,
        find.text('Scan complete - 1 device found'),
      );
      expect(
        find.byKey(WidgetKey.rescanIconButton.key),
        findsOneWidget,
        reason: 'the page should offer rescan once the scan finishes',
      );
      expect(fakeScanner.startCalls, 1);
    });

    testWidgets('a refused completion alert does not strand the scan',
        (tester) async {
      // The notification plugin is the one thing that can fail after the
      // results are already stored, so drive it with a platform that refuses
      // the show and confirm the screen still settles on the results.
      final fakeScanner = await _installFakeScanner([
        const DeviceData(
          id: 1,
          internetAddress: '192.168.1.42',
          macAddress: 'AA:BB:CC:DD:EE:FF',
          hostMake: 'Test host',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
          scanId: 0,
        ),
      ]);
      final originalPlugin =
          NotificationService.flutterLocalNotificationsPlugin;
      final originalTestingFlag = globals.testingActive;
      final originalIgnorePlatformCheck =
          NotificationService.debugIgnorePlatformCheck;
      final originalNetworkInfo = NetworkInfoPlatform.instance;
      final plugin = _RefusingNotificationPlugin();
      NotificationService.flutterLocalNotificationsPlugin = plugin;
      NetworkInfoPlatform.instance = _StubNetworkInfoPlatform();
      // Testing mode returns before the plugin is reached, and Windows skips
      // the alert by design outside this test, so both flags have to be
      // cleared for the refusal to be exercised. Nothing here depends on the
      // other testing-mode branches: the scanner is faked and the channel
      // mocks are installed by setUp.
      globals.testingActive = false;
      NotificationService.debugIgnorePlatformCheck = true;
      addTearDown(() {
        globals.testingActive = originalTestingFlag;
        NotificationService.debugIgnorePlatformCheck =
            originalIgnorePlatformCheck;
        NetworkInfoPlatform.instance = originalNetworkInfo;
        NotificationService.flutterLocalNotificationsPlugin = originalPlugin;
      });

      await tester.pumpWidget(const MyApp(null));
      // Clearing testingActive gates the scan button on a connected Wi-Fi read,
      // and macOS reads its signal through `system_profiler`, which outlasts a
      // guessed number of frames. Wait for the enabled state instead: tapping a
      // disabled button does nothing and the failure looks like a dead route.
      // pumpAndSettle cannot be used because the placeholder becomes an
      // indeterminate progress indicator.
      final devicesButton = find.byKey(WidgetKey.scanForDevicesButton.key);
      final enabledDevicesButton = find.byWidgetPredicate(
        (widget) =>
            widget.key == WidgetKey.scanForDevicesButton.key &&
            widget is FilledButton &&
            widget.onPressed != null,
      );
      await TestUtils.waitForWidget(tester, enabledDevicesButton);
      await tester.ensureVisible(devicesButton);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(devicesButton);
      await TestUtils.waitForWidget(tester, find.text('Find devices'));

      await TestUtils.waitForAnyWidget(
        tester,
        find.text('Scan complete - 1 device found'),
      );
      expect(
        find.byKey(WidgetKey.rescanIconButton.key),
        findsOneWidget,
        reason: 'a refused alert must not leave the page on its scanning state',
      );
      // The alert is attempted only once the screen has settled on results.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      expect(plugin.showCalls, 1, reason: 'the alert must still be attempted');
      expect(fakeScanner.startCalls, 1);
    });

    testWidgets('HomePage pull to refresh works', (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      // Verify RefreshIndicator is present
      expect(find.byType(RefreshIndicator), findsOneWidget);

      // Perform pull-to-refresh gesture
      await tester.fling(
        find.byType(RefreshIndicator),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();

      // Page should still be visible (no crash)
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('sidebar selection replaces the dashboard content',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.tapNavigationItem('Check a website', tester, find);

      expect(find.byType(PingPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);

      await TestUtils.tapHomeButton(tester, find);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('Settings remains available from the sidebar footer',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.tapSettingsButton(tester, find);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsPage), findsOneWidget);
    });

    testWidgets(
        'HomePage displays connection path connectors and opens troubleshoot dialog',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      // Verify connection path section is shown
      expect(find.text('CONNECTION PATH'), findsOneWidget);

      // Verify device to router connector exists
      final deviceToRouterFinder =
          find.byKey(WidgetKey.deviceToRouterConnector.key);
      await TestUtils.waitForWidget(tester, deviceToRouterFinder);

      // Verify router to internet connector exists
      final routerToInternetFinder =
          find.byKey(WidgetKey.routerToInternetConnector.key);
      expect(routerToInternetFinder, findsOneWidget);

      // Verify the connection status text is displayed
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.data == 'Connected' ||
                  widget.data == 'Disconnected' ||
                  widget.data == 'Checking…'),
        ),
        findsWidgets,
      );

      // Tap device to router connector to open dialog
      await tester.tap(deviceToRouterFinder);
      await tester.pumpAndSettle();

      // Verify NetworkTroubleshootDialog appears
      expect(find.byType(NetworkTroubleshootDialog), findsOneWidget);

      // Close the dialog
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(NetworkTroubleshootDialog), findsNothing);

      // Tap router to internet connector to open dialog
      await tester.tap(routerToInternetFinder);
      await tester.pumpAndSettle();

      expect(find.byType(NetworkTroubleshootDialog), findsOneWidget);

      // Close the dialog
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(NetworkTroubleshootDialog), findsNothing);
    });
  });
}
