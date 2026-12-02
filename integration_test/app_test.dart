import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:network_tools_flutter/network_tools_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/helper/app_settings.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/values/globals.dart' as globals;

import 'camera_detection/camera_detection.dart' as camera_detection_test;
import 'device_detail/device_detail.dart' as device_detail_test;
import 'dns/lookup/lookup.dart' as lookup_test;
import 'dns/reverse_lookup/reverse_lookup.dart' as reverse_lookup;
import 'home_page/home_page.dart' as home_page_test;
import 'network_score/network_score.dart' as network_score_test;
import 'network_troubleshooting_test/ping_test/ping.dart' as ping_test;
import 'port_scan/ipv6_port_scan.dart' as ipv6_port_scan_test;
import 'scan_insights/scan_insights.dart' as scan_insights_test;
import 'scan_report/scan_report.dart' as scan_report_test;
import 'server_checker/server_checker_test.dart' as server_checker_test;
import 'settings/settings.dart' as settings_test;
import 'settings/test_utils.dart';
import 'speed_test/speed_test.dart' as speed_test_test;
import 'subnet_calculator.dart' as subnet_calculator_test;
import 'test_port.dart';
import 'wake_on_lan/wake_on_lan_test.dart' as wake_on_lan_test;
import 'wifi_test/wifi_test_runner.dart' as wifi_test_runner;

/// Single integration-test entry point. Nested suites omit the `_test.dart`
/// suffix so `flutter test integration_test` does not launch a separate app
/// per file (which fails on macOS with "Unable to start the app on the device").
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  globals.testingActive = true;
  NotificationService.skipPermissionRequests = true;
  late ServerSocket server;

  setUp(() {
    // The suites assert the English strings, so pin the language: a machine
    // whose session language is German would otherwise render the whole app in
    // German. The entry point resolves through the binding's locale list, so
    // this pin is what the app reads, not just what Flutter falls back to.
    binding.platformDispatcher.localesTestValue = const [Locale('en')];
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTesting();
    TestUtils.configureAndroidChannelMocks();
  });

  setUpAll(() async {
    configureDependencies(Env.test);
    final appDocDirectory = await getApplicationDocumentsDirectory();
    await configureNetworkToolsFlutter(appDocDirectory.path);
    //open a port in shared way because of portscanner using same,
    //if passed false then two hosts come up in search and breaks test.
    server =
        await ServerSocket.bind(InternetAddress.anyIPv4, port, shared: true);
    port = server.port;
    debugPrint("Opened port in this machine at $port");
  });

  wifi_test_runner.main();
  ping_test.main();
  ipv6_port_scan_test.main();
  lookup_test.main();
  reverse_lookup.main();
  settings_test.main();
  home_page_test.main();
  camera_detection_test.main();
  wake_on_lan_test.main();
  server_checker_test.main();
  device_detail_test.main();
  scan_report_test.main();
  scan_insights_test.main();
  speed_test_test.main();
  network_score_test.main();
  subnet_calculator_test.main();

  tearDownAll(() {
    server.close();
  });
}
