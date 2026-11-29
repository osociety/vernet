import 'package:flutter/services.dart';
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
import 'package:vernet/pages/camera_detection/camera_detection_page.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/services/impls/device_scanner_service.dart';
import 'package:vernet/values/globals.dart' as globals;
import 'package:vernet/values/keys.dart';

import '../settings/test_utils.dart';

class _FakeScannerService implements DeviceScannerService {
  _FakeScannerService(this.devices);

  final List<DeviceData> devices;
  final List<String> scannedSubnets = [];

  @override
  Stream<DeviceData> startNewScan(
    String subnet,
    String ip,
    String gatewayIp, {
    void Function(double progress)? onProgress,
  }) {
    scannedSubnets.add(subnet);
    onProgress?.call(100);
    return Stream<DeviceData>.fromIterable(devices);
  }

  @override
  Future<Stream<List<DeviceData>>> getOnGoingScan() async =>
      const Stream<List<DeviceData>>.empty();

  @override
  Future<int> getCurrentDevicesCount() async => devices.length;
}

/// The `dev.fluttercommunity.plus/network_info` mock installed by `setUp` only
/// reaches Android, iOS and macOS: on Linux and Windows network_info_plus
/// registers a pure-Dart implementation that never touches the channel. Without
/// a stubbed platform instance those legs report no gateway, the page derives
/// an empty subnet and the fake scanner records `''` instead of
/// `192.168.1`.
class _StubNetworkInfoPlatform extends NetworkInfoPlatform {
  @override
  Future<String?> getWifiIP() async => '192.168.1.10';

  @override
  Future<String?> getWifiBSSID() async => '00:11:22:33:44:55';

  @override
  Future<String?> getWifiName() async => 'Mock WiFi';

  @override
  Future<String?> getWifiGatewayIP() async => '192.168.1.1';

  @override
  Future<String?> getWifiSubmask() async => '255.255.255.0';
}

const _camera = DeviceData(
  id: 9001,
  internetAddress: '192.168.1.77',
  macAddress: 'AA:BB:CC:DD:EE:77',
  hostMake: 'Driveway camera',
  vendorName: 'Hikvision',
  currentDeviceIp: '192.168.1.10',
  gatewayIp: '192.168.1.1',
  scanId: 0,
  deviceType: 'Unknown Device',
  openPorts: '554,80',
);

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

    final originalNetworkInfo = NetworkInfoPlatform.instance;
    NetworkInfoPlatform.instance = _StubNetworkInfoPlatform();
    addTearDown(() => NetworkInfoPlatform.instance = originalNetworkInfo);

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
          default:
            return null;
        }
      },
    );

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

  group('CameraDetectionPage Integration Tests', () {
    testWidgets('home opens camera detection and a suspect can be dismissed',
        (tester) async {
      final scanner = await _installFakeScanner(const [_camera]);

      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      final cameraButton = find.byKey(WidgetKey.cameraDetectionButton.key);
      await TestUtils.waitForWidget(tester, cameraButton);
      await tester.ensureVisible(cameraButton);
      await tester.pumpAndSettle();

      await tester.tap(cameraButton);
      await TestUtils.waitForWidget(tester, find.byType(CameraDetectionPage));

      final suspect = find.text('1 suspected camera');
      await TestUtils.waitForAnyWidget(tester, suspect);
      // The route slide is still running when the first frame with the text
      // appears, and a tap computed then lands outside the window.
      await tester.pumpAndSettle();
      expect(find.text('Driveway camera'), findsOneWidget);
      expect(find.text('Maker: Hikvision'), findsOneWidget);
      expect(find.text('High confidence'), findsOneWidget);
      expect(scanner.scannedSubnets, ['192.168.1']);

      await tester.tap(find.byKey(CameraDetectionPage.dismissKey(_camera)));
      await tester.pumpAndSettle();

      expect(find.text('No camera-like devices found'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('cameraDetection.dismissed'),
        contains('ip:192.168.1.77'),
      );
    });
  });
}
