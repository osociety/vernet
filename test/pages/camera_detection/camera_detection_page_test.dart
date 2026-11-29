import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/models/wifi_info.dart';
import 'package:vernet/models/wifi_metrics.dart';
import 'package:vernet/pages/camera_detection/camera_detection_page.dart';
import 'package:vernet/values/keys.dart';

import '../../helpers/test_helpers.dart';

final _wifi = WifiInfo(
  '192.168.1.10',
  '00:11:22:33:44:55',
  'Mock WiFi',
  false,
  '192.168.1.1',
  true,
  const WifiNetworkMetrics(
    rawRssi: -50,
    normalizedLevel: 3,
    quality: WifiSignalQuality.excellent,
  ),
);

DeviceData _camera({int id = 1, String ip = '192.168.1.50'}) {
  return DeviceData(
    id: id,
    scanId: 1,
    internetAddress: ip,
    currentDeviceIp: '192.168.1.10',
    gatewayIp: '192.168.1.1',
    vendorName: 'Hikvision',
    hostMake: 'Front Door',
    deviceType: 'Unknown Device',
    openPorts: '554,80',
  );
}

Widget _page(CameraScanStarter starter, {Locale locale = const Locale('en')}) {
  return wrapWithDarkThemeProvider(
    child: wrapWithLocalizations(
      locale: locale,
      child: CameraDetectionPage(wifiInfo: _wifi, scanStarter: starter),
    ),
  );
}

CameraScanStarter _starter(List<DeviceData> devices) =>
    (subnet, ip, gateway, {onProgress}) => Stream.fromIterable(devices);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('lists a suspect with its confidence, maker and ports',
      (tester) async {
    final l10n = l10nEn();
    await tester.pumpWidget(_page(_starter([_camera()])));
    await tester.pumpAndSettle();

    expect(find.text(l10n.cameraDetectionTitle), findsOneWidget);
    expect(find.text(l10n.cameraDetectionDisclaimer), findsOneWidget);
    expect(find.text('Front Door'), findsOneWidget);
    expect(find.text('192.168.1.50'), findsOneWidget);
    expect(find.text(l10n.cameraConfidenceHigh), findsOneWidget);
    expect(find.text(l10n.cameraManufacturer('Hikvision')), findsOneWidget);
    expect(find.text(l10n.cameraOpenPorts('80, 554')), findsOneWidget);
    expect(find.text(l10n.cameraSignalVendor), findsOneWidget);
    expect(find.text(l10n.cameraSignalRtsp), findsOneWidget);
    expect(find.text(l10n.cameraDetectionResultsOne), findsOneWidget);
  });

  testWidgets('an unnamed host is still listed when a camera port is open',
      (tester) async {
    final l10n = l10nEn();
    const unnamed = DeviceData(
      id: 2,
      scanId: 1,
      internetAddress: '192.168.1.60',
      currentDeviceIp: '192.168.1.10',
      gatewayIp: '192.168.1.1',
      hostMake: 'Generic Device',
      deviceType: 'Camera',
      openPorts: '554,80',
    );

    await tester.pumpWidget(_page(_starter([unnamed])));
    await tester.pumpAndSettle();

    expect(find.text(l10n.deviceTypeCamera), findsOneWidget);
    expect(find.text(l10n.cameraConfidenceMedium), findsOneWidget);
    expect(find.text(l10n.cameraSignalRtsp), findsOneWidget);
  });

  testWidgets('shows progress and live count while the scan runs',
      (tester) async {
    final l10n = l10nEn();
    final controller = StreamController<DeviceData>();
    addTearDown(() {
      unawaited(controller.close());
    });

    await tester.pumpWidget(
      _page(
        (subnet, ip, gateway, {onProgress}) {
          onProgress?.call(40);
          return controller.stream;
        },
      ),
    );
    await tester.pump();

    expect(find.text(l10n.cameraDetectionScanning), findsOneWidget);
    expect(find.text(l10n.cameraDetectionProgress('40')), findsOneWidget);

    controller.add(_camera());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(l10n.cameraDetectionFoundSoFarOne), findsOneWidget);

    unawaited(controller.close());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text(l10n.cameraDetectionResultsOne), findsOneWidget);
    expect(find.text(l10n.cameraDetectionScanning), findsNothing);
  });

  testWidgets('an empty scan says nothing looked like a camera',
      (tester) async {
    final l10n = l10nEn();
    await tester.pumpWidget(_page(_starter(const [])));
    await tester.pumpAndSettle();

    expect(find.text(l10n.cameraDetectionNoCameras), findsOneWidget);
    expect(find.text(l10n.cameraDetectionNoCamerasHint), findsOneWidget);
    expect(
      find.byKey(WidgetKey.cameraDetectionRescanButton.key),
      findsOneWidget,
    );
  });

  testWidgets('a failed scan offers a retry', (tester) async {
    final l10n = l10nEn();
    var attempts = 0;
    await tester.pumpWidget(
      _page((subnet, ip, gateway, {onProgress}) {
        attempts++;
        return Stream<DeviceData>.error(StateError('boom'));
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.cameraDetectionScanFailed), findsOneWidget);

    await tester.tap(find.byKey(WidgetKey.cameraDetectionRescanButton.key));
    await tester.pumpAndSettle();

    expect(attempts, 2);
  });

  testWidgets('marking a device as not a camera hides it and can be undone',
      (tester) async {
    final l10n = l10nEn();
    final camera = _camera();
    await tester.pumpWidget(_page(_starter([camera])));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(CameraDetectionPage.dismissKey(camera)));
    await tester.pumpAndSettle();

    expect(find.byKey(CameraDetectionPage.tileKey(camera)), findsNothing);
    expect(find.text(l10n.cameraDetectionNoCameras), findsOneWidget);
    expect(find.text(l10n.cameraDetectionDismissed), findsOneWidget);

    await tester.tap(find.text(l10n.cameraDetectionUndo));
    await tester.pumpAndSettle();

    expect(find.byKey(CameraDetectionPage.tileKey(camera)), findsOneWidget);
  });

  testWidgets('a dismissal saved earlier keeps the device out of the list',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'cameraDetection.dismissed': '["ip:192.168.1.50"]',
    });
    final l10n = l10nEn();

    await tester.pumpWidget(_page(_starter([_camera()])));
    await tester.pumpAndSettle();

    expect(find.text(l10n.cameraDetectionNoCameras), findsOneWidget);
  });

  testWidgets('the blocking help lists the router steps', (tester) async {
    final l10n = l10nEn();
    final camera = _camera();
    await tester.pumpWidget(_page(_starter([camera])));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(CameraDetectionPage.blockHelpKey(camera)));
    await tester.pumpAndSettle();

    expect(find.text(l10n.cameraBlockTitle), findsOneWidget);
    expect(find.text(l10n.cameraBlockStepOpenRouter), findsOneWidget);
    expect(find.text(l10n.cameraBlockStepNotYours), findsOneWidget);
    expect(find.text(l10n.cameraBlockOpenRouter), findsOneWidget);
  });

  testWidgets('renders in German', (tester) async {
    final l10n = l10nDe();
    await tester.pumpWidget(
      _page(_starter([_camera()]), locale: const Locale('de')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kameraerkennung'), findsOneWidget);
    expect(find.text(l10n.cameraDetectionNotACamera), findsOneWidget);
    expect(find.text(l10n.cameraManufacturer('Hikvision')), findsOneWidget);
  });

  testWidgets('lays out at phone width without overflowing', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_page(_starter([_camera()])));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(CameraConfidenceChip), findsOneWidget);
  });

  testWidgets('lays out at desktop width without overflowing', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_page(_starter([_camera()])));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(CameraConfidenceChip), findsOneWidget);
  });

  testWidgets('the disclaimer stays reachable while results scroll',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cameras = [
      for (var index = 0; index < 8; index++)
        _camera(id: index + 1, ip: '192.168.1.${50 + index}'),
    ];
    await tester.pumpWidget(_page(_starter(cameras)));
    await tester.pumpAndSettle();

    expect(find.text(l10nEn().cameraDetectionDisclaimer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
