import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/database_service.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/helper/app_settings.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/l10n/app_localizations.dart';
import 'package:vernet/models/device_risk.dart';
import 'package:vernet/pages/host_scan_page/host_scan_bloc/host_scan_bloc.dart';
import 'package:vernet/pages/host_scan_page/host_scan_page.dart';
import 'package:vernet/providers/dark_theme_provider.dart';
import 'package:vernet/repository/drift/known_device_repository.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/services/device_trust_service.dart';
import 'package:vernet/services/impls/device_scanner_service.dart';
import 'package:vernet/ui/adaptive/adaptive_list.dart';
import 'package:vernet/ui/adaptive/shell_chrome.dart';
import 'package:vernet/ui/device_risk_chip.dart';
import 'package:vernet/ui/device_trust_badge.dart';
import 'package:vernet/values/globals.dart' as globals;
import 'package:vernet/values/keys.dart';

class _FakeScannerService implements DeviceScannerService {
  _FakeScannerService({this.devices = const []});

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
    if (devices.isEmpty) {
      // The gate tests only care that the scan was started; failing here keeps
      // the bloc handler short-lived so it can be closed cleanly.
      throw StateError('scan started');
    }
    onProgress?.call(100);
    return Stream<DeviceData>.fromIterable(devices);
  }

  @override
  Future<Stream<List<DeviceData>>> getOnGoingScan() async =>
      const Stream<List<DeviceData>>.empty();

  @override
  Future<int> getCurrentDevicesCount() async => devices.length;
}

class _InMemoryDatabaseService implements DatabaseService<AppDatabase> {
  _InMemoryDatabaseService(this.db);

  final AppDatabase db;

  @override
  Future<AppDatabase?> open() async => db;
}

/// Keeps the scan open so the in-progress layout can be inspected.
class _PendingScannerService implements DeviceScannerService {
  _PendingScannerService(this.controller);

  final StreamController<DeviceData> controller;
  int startCalls = 0;

  @override
  Stream<DeviceData> startNewScan(
    String subnet,
    String ip,
    String gatewayIp, {
    void Function(double progress)? onProgress,
  }) {
    startCalls++;
    onProgress?.call(0);
    return controller.stream;
  }

  @override
  Future<Stream<List<DeviceData>>> getOnGoingScan() async =>
      const Stream<List<DeviceData>>.empty();

  @override
  Future<int> getCurrentDevicesCount() async => 0;
}

class _MockNotificationPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeScannerService scanner;
  late HostScanBloc bloc;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTesting();
    globals.testingActive = true;
    await getIt.reset();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/network_info'),
      (call) async => switch (call.method) {
        'wifiIPAddress' => '192.168.1.10',
        'wifiGatewayAddress' => '192.168.1.1',
        _ => null,
      },
    );

    scanner = _FakeScannerService();
    getIt.registerSingleton<DeviceScannerService>(scanner);
    bloc = HostScanBloc();
    getIt.registerSingleton<HostScanBloc>(bloc);
  });

  tearDown(() async {
    // The BlocProvider owns the bloc and closes it with the page.
    globals.testingActive = true;
    NotificationService.debugIgnorePlatformCheck = false;
    NotificationService.flutterLocalNotificationsPlugin =
        FlutterLocalNotificationsPlugin();
    await getIt.reset();
  });

  /// Drift schedules a zero-delay timer when the badge query is cancelled, and
  /// the binding fails the test if it is still pending at the end. Advancing
  /// five seconds also expires any snackbar timer.
  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  Future<DeviceTrustService> registerTrustService() async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final service = DeviceTrustService(
      KnownDeviceRepository(_InMemoryDatabaseService(db)),
    );
    getIt.registerSingleton<DeviceTrustService>(service);
    return service;
  }

  /// Opens the scan page and drives [fake] to completion.
  ///
  /// Initialisation awaits real network-interface IO and the trust pass writes
  /// through drift, so real delays alternate with the fake-time pumps that
  /// flush the bloc and the route, as in the suites above.
  Future<void> runScan(
    WidgetTester tester,
    _FakeScannerService fake,
  ) async {
    await getIt.unregister<DeviceScannerService>();
    getIt.registerSingleton<DeviceScannerService>(fake);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider<DarkThemeProvider>(
        create: (_) => DarkThemeProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    PageRouteBuilder<void>(
                      pageBuilder: (_, __, ___) => HostScanPage(),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    for (var i = 0;
        i < 60 && (fake.startCalls == 0 || bloc.state is! LoadSuccess);
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(bloc.state, isA<LoadSuccess>());
  }

  Finder tileOf(String name) => find.ancestor(
        of: find.text(name),
        matching: find.byType(AdaptiveListTile),
      );

  DeviceTrustBadge badgeIn(WidgetTester tester, Finder tile) =>
      tester.widget<DeviceTrustBadge>(
        find.descendant(of: tile, matching: find.byType(DeviceTrustBadge)),
      );

  DeviceRiskChip riskChipIn(WidgetTester tester, Finder tile) =>
      tester.widget<DeviceRiskChip>(
        find.descendant(of: tile, matching: find.byType(DeviceRiskChip)),
      );

  testWidgets('starts the scan only after the route transition completes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  PageRouteBuilder<void>(
                    pageBuilder: (_, __, ___) => HostScanPage(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(HostScanPage), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(
      bloc.state.maybeMap(initial: (_) => true, orElse: () => false),
      isTrue,
      reason: 'the scan must not start while the push animation is running',
    );

    expect(scanner.startCalls, 0);

    await tester.pump(const Duration(milliseconds: 250));
    // Initialization awaits real network-interface IO, which needs the real
    // event loop; alternate it with fake-time pumps that flush bloc events.
    for (var i = 0; i < 20 && scanner.startCalls == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(scanner.startCalls, 1);
    expect(
      bloc.state.maybeMap(initial: (_) => false, orElse: () => true),
      isTrue,
    );
  });

  testWidgets('starts the scan when the transition never completes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  PageRouteBuilder<void>(
                    transitionDuration: const Duration(seconds: 30),
                    pageBuilder: (_, __, ___) => HostScanPage(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    for (var i = 0; i < 20 && scanner.startCalls == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(
      scanner.startCalls,
      1,
      reason: 'a window that stops drawing frames must still start the scan',
    );

    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('finishes the scan when the completion alert is refused',
      (tester) async {
    // The beta report: scanning stopped on "Found … so far" with the bar frozen
    // at "Scanning 100%". The notification ran before the success emit and
    // outside the try, so a platform that refused the show strand the page.
    final scanner = _FakeScannerService(devices: const [
      DeviceData(
        id: 1,
        internetAddress: '192.168.1.42',
        hostMake: 'Test host',
        currentDeviceIp: '192.168.1.10',
        gatewayIp: '192.168.1.1',
        scanId: 1,
      ),
    ]);
    await getIt.unregister<DeviceScannerService>();
    getIt.registerSingleton<DeviceScannerService>(scanner);

    final plugin = _MockNotificationPlugin();
    when(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    ).thenThrow(Exception('notification channel unavailable'));
    globals.testingActive = false;
    NotificationService.debugIgnorePlatformCheck = true;
    NotificationService.flutterLocalNotificationsPlugin = plugin;

    await tester.pumpWidget(
      // AdaptiveListTile reads the theme provider, which the app installs above
      // MaterialApp; without it the results header builds as an error widget.
      ChangeNotifierProvider<DarkThemeProvider>(
        create: (_) => DarkThemeProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    PageRouteBuilder<void>(
                      pageBuilder: (_, __, ___) => HostScanPage(),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Resolution awaits real interface IO, so alternate real delays with the
    // fake-time pumps that drive the bloc and the route.
    for (var i = 0;
        i < 40 && (scanner.startCalls == 0 || bloc.state is! LoadSuccess);
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(scanner.startCalls, greaterThan(0));
    expect(bloc.state, isA<LoadSuccess>());

    // The alert is attempted after the screen has already settled on results.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    verify(() => plugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        )).called(1);

    // The header and the snackbar both carry the count; the progress row and
    // its "Scanning 100%" label must be gone, with rescan offered.
    expect(find.text('Scan complete - 1 device found'), findsWidgets);
    expect(find.textContaining('Scanning '), findsNothing);
    expect(find.byKey(WidgetKey.rescanIconButton.key), findsOneWidget);
  });

  // On a phone the shell owns the heading and offers no action slot to the
  // page, so the page must not stack a second bar under it and its history
  // entry has to ride in the results header instead.
  testWidgets('gives the heading to the shell and history to the results',
      (tester) async {
    final scanner = _FakeScannerService(devices: const [
      DeviceData(
        id: 1,
        internetAddress: '192.168.1.42',
        hostMake: 'Test host',
        currentDeviceIp: '192.168.1.10',
        gatewayIp: '192.168.1.1',
        scanId: 1,
      ),
    ]);
    await getIt.unregister<DeviceScannerService>();
    getIt.registerSingleton<DeviceScannerService>(scanner);

    await tester.pumpWidget(
      ChangeNotifierProvider<DarkThemeProvider>(
        create: (_) => DarkThemeProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(title: const Text('Scan your network')),
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    PageRouteBuilder<void>(
                      // What the shell builds: its own bar, then the
                      // page under a scope that says the heading is taken.
                      pageBuilder: (_, __, ___) => Scaffold(
                        appBar: AppBar(title: const Text('Scan your network')),
                        body: ShellChrome(
                          child: HostScanPage(),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    for (var i = 0;
        i < 40 && (scanner.startCalls == 0 || bloc.state is! LoadSuccess);
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(bloc.state, isA<LoadSuccess>());
    expect(
      find.byType(AppBar),
      findsOneWidget,
      reason: 'the page must not add a bar below the shell heading',
    );
    expect(find.text('Find devices'), findsNothing);
    expect(find.byKey(WidgetKey.scanHistoryIconButton.key), findsOneWidget);
  });

  testWidgets('marks each discovered device with its trust badge',
      (tester) async {
    final trustService = await registerTrustService();
    await trustService.addTrustedMac(
      '00:03:93:AA:BB:01',
      label: 'Trusted host',
    );
    await trustService.setTrusted(
      const DeviceData(
        id: 2,
        scanId: 1,
        internetAddress: '192.168.1.43',
        macAddress: '00:03:93:AA:BB:02',
        currentDeviceIp: '192.168.1.10',
        gatewayIp: '192.168.1.1',
        hostMake: 'Untrusted host',
      ),
      false,
    );

    await runScan(
      tester,
      _FakeScannerService(devices: const [
        DeviceData(
          id: 1,
          scanId: 1,
          internetAddress: '192.168.1.42',
          macAddress: '00:03:93:AA:BB:01',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
          hostMake: 'Trusted host',
        ),
        DeviceData(
          id: 2,
          scanId: 1,
          internetAddress: '192.168.1.43',
          macAddress: '00:03:93:AA:BB:02',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
          hostMake: 'Untrusted host',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DeviceTrustBadge), findsNWidgets(2));
    expect(badgeIn(tester, tileOf('Trusted host')).trusted, isTrue);
    expect(badgeIn(tester, tileOf('Untrusted host')).trusted, isFalse);

    await disposeTree(tester);
  });

  testWidgets('shows each device risk tier as a chip', (tester) async {
    await runScan(
      tester,
      _FakeScannerService(devices: const [
        DeviceData(
          id: 1,
          scanId: 1,
          internetAddress: '192.168.1.42',
          macAddress: '00:03:93:AA:BB:01',
          vendorName: 'Acme',
          hostMake: 'Office printer',
          deviceType: 'Printer',
          openPorts: '631',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
        ),
        DeviceData(
          id: 2,
          scanId: 1,
          internetAddress: '192.168.1.43',
          macAddress: '00:03:93:AA:BB:02',
          vendorName: 'Acme',
          hostMake: 'Legacy box',
          deviceType: 'Printer',
          openPorts: '23',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
        ),
        DeviceData(
          id: 3,
          scanId: 1,
          internetAddress: '192.168.1.44',
          macAddress: '00:03:93:AA:BB:03',
          vendorName: 'Acme',
          hostMake: 'Mystery box',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(riskChipIn(tester, tileOf('Office printer')).level,
        DeviceRiskLevel.low);
    expect(
        riskChipIn(tester, tileOf('Legacy box')).level, DeviceRiskLevel.high);
    expect(riskChipIn(tester, tileOf('Mystery box')).level,
        DeviceRiskLevel.medium);

    // The chips have to fit the row on a phone as well as on a desktop.
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await disposeTree(tester);
  });

  testWidgets('labels a device by its number of open ports', (tester) async {
    await runScan(
      tester,
      _FakeScannerService(devices: const [
        DeviceData(
          id: 1,
          scanId: 1,
          internetAddress: '192.168.1.42',
          macAddress: '00:03:93:AA:BB:01',
          vendorName: 'Acme',
          hostMake: 'Office printer',
          deviceType: 'Printer',
          openPorts: '631,9100',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('2 open ports'), findsOneWidget);
    expect(find.textContaining('631'), findsNothing);
    expect(find.textContaining('9100'), findsNothing);

    await disposeTree(tester);
  });

  testWidgets('filters the list into cameras and other devices',
      (tester) async {
    await runScan(
      tester,
      _FakeScannerService(devices: const [
        DeviceData(
          id: 1,
          scanId: 1,
          internetAddress: '192.168.1.42',
          macAddress: '00:03:93:AA:BB:01',
          hostMake: 'Front door',
          openPorts: '554,80',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
        ),
        DeviceData(
          id: 2,
          scanId: 1,
          internetAddress: '192.168.1.43',
          macAddress: '00:03:93:AA:BB:02',
          hostMake: 'Office printer',
          deviceType: 'Printer',
          openPorts: '631',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Front door'), findsOneWidget);
    expect(find.text('Office printer'), findsOneWidget);
    expect(find.text('All (2)'), findsOneWidget);
    expect(find.text('Devices (1)'), findsOneWidget);
    expect(find.text('Cameras (1)'), findsOneWidget);

    await tester.tap(find.text('Cameras (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Front door'), findsOneWidget);
    expect(find.text('Office printer'), findsNothing);

    await tester.tap(find.text('Devices (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Front door'), findsNothing);
    expect(find.text('Office printer'), findsOneWidget);

    await disposeTree(tester);
  });

  testWidgets('pins the progress bar first and drops the percentage',
      (tester) async {
    final controller = StreamController<DeviceData>();
    final scanner = _PendingScannerService(controller);
    await getIt.unregister<DeviceScannerService>();
    getIt.registerSingleton<DeviceScannerService>(scanner);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider<DarkThemeProvider>(
        create: (_) => DarkThemeProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    PageRouteBuilder<void>(
                      pageBuilder: (_, __, ___) => HostScanPage(),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    bool loading() => bloc.state.maybeMap(
          loadInProgress: (_) => true,
          orElse: () => false,
        );
    for (var i = 0; i < 40 && (scanner.startCalls == 0 || !loading()); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(loading(), isTrue);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      find.byType(CircularProgressIndicator),
      findsNothing,
      reason: 'the thin bar replaces the full-screen spinner',
    );
    expect(
      find.textContaining('%'),
      findsNothing,
      reason: 'the percentage line was dropped to free vertical space',
    );

    await controller.close();
    await disposeTree(tester);
  });

  testWidgets('long-press flips a device between untrusted and trusted',
      (tester) async {
    final trustService = await registerTrustService();
    const host = DeviceData(
      id: 1,
      scanId: 1,
      internetAddress: '192.168.1.42',
      macAddress: '00:03:93:AA:BB:01',
      currentDeviceIp: '192.168.1.10',
      gatewayIp: '192.168.1.1',
      hostMake: 'Living room TV',
    );
    await trustService.setTrusted(host, false);

    await runScan(
      tester,
      _FakeScannerService(devices: const [host]),
    );
    await tester.pumpAndSettle();

    expect(badgeIn(tester, tileOf('Living room TV')).trusted, isFalse);

    await tester.longPress(tileOf('Living room TV'));
    await tester.pumpAndSettle();

    expect((await trustService.getAll()).single.trusted, isTrue);
    expect(badgeIn(tester, tileOf('Living room TV')).trusted, isTrue);
    expect(find.textContaining('is now trusted'), findsOneWidget);

    await disposeTree(tester);
  });

  testWidgets('records the finished scan in the trust registry',
      (tester) async {
    final trustService = await registerTrustService();

    await runScan(
      tester,
      _FakeScannerService(devices: const [
        DeviceData(
          id: 1,
          scanId: 1,
          internetAddress: '192.168.1.42',
          macAddress: '00:03:93:AA:BB:01',
          currentDeviceIp: '192.168.1.10',
          gatewayIp: '192.168.1.1',
          hostMake: 'Living room TV',
        ),
      ]),
    );

    // The trust pass runs after the result is on screen, so it needs the real
    // event loop to reach the drift write.
    for (var i = 0; i < 20; i++) {
      if ((await trustService.getAll()).isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    final rows = await trustService.getAll();
    expect(rows, hasLength(1));
    expect(rows.single.deviceKey, 'mac:00:03:93:aa:bb:01');
    expect(
      rows.single.trusted,
      isTrue,
      reason: 'the first scan establishes the trusted baseline',
    );

    await disposeTree(tester);
  });
}
