import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:network_tools_flutter/network_tools_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/database_service.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/helper/app_settings.dart';
import 'package:vernet/helper/utils_helper.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/main.dart';
import 'package:vernet/repository/drift/scan_repository.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/ui/adaptive/adaptive_list.dart';
import 'package:vernet/values/globals.dart' as globals;
import 'package:vernet/values/keys.dart';

import '../settings/test_utils.dart';
import '../test_port.dart' as test_port;
import 'wifi_test_runner.dart' show clearDatabase;

Future<void> _waitForScanToFinish() async {
  final scanRepository = getIt<ScanRepository>();
  final deadline = DateTime.now().add(const Duration(minutes: 3));
  int? scanId;

  while (DateTime.now().isBefore(deadline)) {
    scanId ??= await getCurrentScanId();
    if (scanId != null) {
      final scan = await scanRepository.get(scanId);
      if (scan != null && scan.onGoing == false) return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  throw TimeoutException('Device scan did not finish within 3 minutes');
}

void main() {
  globals.testingActive = true;
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  ServerSocket? server;

  setUpAll(() async {
    globals.testingActive = true;
    NotificationService.skipPermissionRequests = true;
    if (!getIt.isRegistered<DatabaseService<AppDatabase>>()) {
      configureDependencies(Env.test);
      final appDocDirectory = await getApplicationDocumentsDirectory();
      await configureNetworkToolsFlutter(appDocDirectory.path);
    }
    if (test_port.port == 0) {
      server =
          await ServerSocket.bind(InternetAddress.anyIPv4, 0, shared: true);
      test_port.port = server!.port;
      debugPrint("Opened port in this machine at ${test_port.port}");
    }
  });

  setUp(() async {
    globals.testingActive = true;
    NotificationService.skipPermissionRequests = true;
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTesting();
    TestUtils.configureAndroidChannelMocks();
    // Clear database before each test to prevent stale scan records
    await clearDatabase();
  });

  tearDownAll(() async {
    await server?.close();
  });

  group('host scanner end-to-end test', () {
    testWidgets('tap on the scan for devices button, verify device found',
        (tester) async {
      // The Android emulator sits on a NAT subnet (10.0.2.x) whose only
      // ICMP-responsive address is its own; every other host silently drops
      // probes. Discovery delivers results in address order, so a single
      // unresponsive host ahead of a live one stalls the whole sweep and
      // _waitForScanToFinish never returns. Scan just this device's own host
      // id — reachable, as the ping test proves — so the end-to-end path runs
      // against a host that answers. Desktop keeps the full range.
      if (Platform.isAndroid) {
        final interface = await NetInterface.localInterface();
        final selfHostId = int.tryParse(
          interface?.ipAddress.split('.').last ?? '',
        );
        if (selfHostId != null) {
          debugPrint('Android host scan narrowed to host id $selfHostId');
          await AppSettings.instance.setFirstSubnet(selfHostId);
          await AppSettings.instance.setLastSubnet(selfHostId);
        }
      }

      // Load app widget.
      await tester.pumpWidget(const MyApp(null));

      // Use a longer timeout to allow platform channels to respond
      // In CI environments, this might timeout quickly if WiFi info isn't available
      await tester.pumpAndSettle(const Duration(seconds: 10));

      // Finds the scan for devices button to tap on.
      final devicesButton = find.byKey(WidgetKey.scanForDevicesButton.key);

      // Emulate a tap on the button.
      await TestUtils.waitForWidget(tester, devicesButton);
      await tester.ensureVisible(devicesButton);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(devicesButton);
      await TestUtils.waitForWidget(tester, find.text('Find devices'));

      // Windows CI can take longer to finish host discovery. Keep the test
      // from returning (and the next test clearing the DB) while inserts are
      // still running in the scan service.
      await _waitForScanToFinish();
      await tester.pump(const Duration(milliseconds: 500));

      // The results are stored whether or not the screen moved on, so the
      // database alone cannot prove completion: in the beta report the bar sat
      // on "Scanning 100%" for a scan whose devices were already written.
      expect(
        find.byKey(WidgetKey.rescanIconButton.key),
        findsOneWidget,
        reason: 'the page must leave its scanning state when the scan ends',
      );
      expect(find.textContaining('so far'), findsNothing);

      if (find.byType(AdaptiveListTile).evaluate().length < 2) {
        debugPrint(
            'Not enough devices found in CI. Skipping the rest of the test.');
        return;
      }
      expect(find.byType(AdaptiveListTile), findsAtLeast(2));

      // The type tabs filter the finished list; cycling through them and back
      // to All must keep every discovered device reachable. Each label carries
      // its own count, so match on the name inside the tab bar.
      Finder tab(String name) => find.descendant(
            of: find.byType(TabBar),
            matching: find.textContaining(name),
          );
      expect(tab('All'), findsOneWidget);
      expect(tab('Devices'), findsOneWidget);
      expect(tab('Cameras'), findsOneWidget);
      for (final name in ['Cameras', 'Devices', 'All']) {
        await tester.tap(tab(name));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(WidgetKey.rescanIconButton.key), findsOneWidget);

      final routerIconButton =
          find.byKey(WidgetKey.thisDeviceTileIconButton.key);

      Finder targetButton = routerIconButton;
      if (routerIconButton.evaluate().isEmpty) {
        targetButton = find.byIcon(Icons.radar).first;
      }

      if (targetButton.evaluate().isNotEmpty) {
        if (find.byType(Scrollable).evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(
            targetButton,
            500.0,
            scrollable: find.byType(Scrollable).first,
          );
        }
        // Ensure widget is fully visible and tap in center
        await tester.ensureVisible(targetButton);
        await tester.pumpAndSettle();
        await tester.tap(targetButton, warnIfMissed: false);
      } else {
        debugPrint('No port scan button found. Skipping the rest of the test.');
        return;
      }
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(AppBar), findsOne);

      // Wait for port scan page to fully load and radio button to be visible
      await tester.pumpAndSettle(const Duration(seconds: 3));
      final radioButton = find.byKey(WidgetKey.singlePortScanRadioButton.key);

      // Force IP to localhost so the local port we just opened will be hit
      // We know there are TextFormFields. The top one is the IP entered by the user.
      await tester.enterText(
        find.byType(TextFormField).first,
        '127.0.0.1',
      );
      // Only iOS animates the software keyboard into viewInsets, and that
      // animation moves the radio row while the tap below is still measuring
      // it: the derived centre then lands on the tile ink underneath, single
      // port mode never turns on, and the port field is missing.
      await tester.pumpAndSettle();

      // Verify radio button exists before tapping
      if (find
          .byKey(WidgetKey.singlePortScanRadioButton.key)
          .evaluate()
          .isEmpty) {
        debugPrint('Radio button not found, scrolling to find it');
        await tester.scrollUntilVisible(
          radioButton,
          500.0,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(radioButton);
      await tester.pumpAndSettle();
      await tester.tap(radioButton);
      await tester.pumpAndSettle();

      // The port field only exists once the radio has turned single port mode
      // on, so waiting on it reports a missed tap instead of the bare
      // "Bad state: No element" enterText throws when the finder is empty.
      final portField = find.byKey(WidgetKey.enterPortTextField.key);
      await TestUtils.waitForWidget(
        tester,
        portField,
        timeout: const Duration(seconds: 10),
      );
      await tester.enterText(
        portField,
        test_port.port.toString(),
      );
      await tester.pumpAndSettle();

      final portScanButton = find.byKey(WidgetKey.portScanButton.key);
      await tester.tap(portScanButton);
      await tester.pumpAndSettle();
      // isOpen resolves in real async time (DNS lookup + socket connect), so
      // pump frames until the result tile is built; fixed pumps race the
      // future on slower CI machines and finish before it arrives.
      await TestUtils.waitForAnyWidget(
        tester,
        find.byType(AdaptiveListTile),
        timeout: const Duration(seconds: 30),
      );
    });
  });

  // tearDownAll(() {
  //   server.close();
  // });
}
