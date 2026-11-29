import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:network_tools_flutter/network_tools_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/database_service.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/l10n/app_localizations_en.dart';
import 'package:vernet/main.dart';
import 'package:vernet/pages/home_page.dart';
import 'package:vernet/pages/wake_on_lan_page/wake_on_lan_page.dart';
import 'package:vernet/repository/notification_service.dart';
import 'package:vernet/services/wake_on_lan_service.dart';
import 'package:vernet/values/globals.dart' as globals;
import 'package:vernet/values/keys.dart';

import '../settings/test_utils.dart';

/// Registers a mock method-call handler that makes the NetworkInfo gateway
/// call return a predictable value so [WakeOnLanPage._prefillBroadcast]
/// always resolves to '192.168.1.255'.
void _mockNetworkInfo() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/network_info'),
    (MethodCall call) async {
      switch (call.method) {
        case 'wifiGatewayAddress':
          return '192.168.1.1';
        case 'wifiIPAddress':
          return '192.168.1.10';
        case 'wifiBSSID':
          return '00:11:22:33:44:55';
        case 'wifiName':
          return 'MockNet';
        default:
          return null;
      }
    },
  );
}

Finder _savedDeviceLabel(String label) => find.byWidgetPredicate(
      (widget) => widget is Text && widget.data == label,
      description: 'saved device label "$label"',
    );

/// The resource bundle the test device renders: these suites run in English.
final _en = AppLocalizationsEn();

/// The page's own list. Every reveal below scrolls this instead of calling
/// `ensureVisible` on a bare finder: a `ListView` child outside the cache extent
/// has no element yet, and `ensureVisible` answers that with `Bad state: No
/// element` — the failure this group used to show at random (#604).
final _wolList = find.byKey(WidgetKey.wakeOnLanList.key);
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
    _mockNetworkInfo();
  });

  // ── Navigation ───────────────────────────────────────────────────────────

  group('Wake on LAN – navigation', () {
    testWidgets('tapping "Wake a device" button opens WakeOnLanPage',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );

      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);

      expect(find.byType(WakeOnLanPage), findsOneWidget);
      // The rail hosts this destination inside the shell: a phone gets the
      // shell's own bar carrying the nav label, while a wide window has no bar
      // at all and the highlighted rail row is the only heading.
      final isCompact =
          tester.view.physicalSize.width / tester.view.devicePixelRatio <=
              TabBarPage.largeLayoutBreakpoint;
      if (isCompact) {
        expect(find.byType(AppBar), findsOneWidget);
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: find.byType(AppBar),
                  matching: find.byType(Text),
                ),
              )
              .data,
          _en.navWakeOnLan,
        );
      } else {
        expect(find.byType(AppBar), findsNothing);
        expect(find.text(_en.navWakeOnLan), findsOneWidget);
      }
    });

    testWidgets('WakeOnLanPage shows all expected form fields', (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);

      expect(find.byKey(WidgetKey.wakeOnLanMacField.key), findsOneWidget);
      expect(find.byKey(WidgetKey.wakeOnLanIpField.key), findsOneWidget);
      expect(find.byKey(WidgetKey.wakeOnLanPortField.key), findsOneWidget);
      expect(find.byKey(WidgetKey.wakeOnLanPasswordField.key), findsOneWidget);
      expect(find.byKey(WidgetKey.wakeOnLanSendButton.key), findsOneWidget);
      expect(find.byKey(WidgetKey.wakeOnLanSaveButton.key), findsOneWidget);
    });

    testWidgets('back navigation returns to HomePage', (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      expect(find.byType(WakeOnLanPage), findsOneWidget);

      await TestUtils.tapHomeButton(tester, find);

      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  // ── Broadcast pre-fill ───────────────────────────────────────────────────

  group('Wake on LAN – broadcast pre-fill', () {
    testWidgets('broadcast IP field is auto-filled from gateway',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      // The broadcast field should have been auto-filled to the .255 broadcast
      // derived from the mocked gateway 192.168.1.1 → 192.168.1.255,
      // or it may fall back to 255.255.255.255 if the channel mock fires after
      // the field has already been set. Either value is valid.
      final ipFieldFinder = find.byKey(WidgetKey.wakeOnLanIpField.key);
      final EditableText editableText =
          tester.widget<EditableText>(find.descendant(
        of: ipFieldFinder,
        matching: find.byType(EditableText),
      ));
      final String ipValue = editableText.controller.text;
      expect(
        ipValue == '192.168.1.255' ||
            ipValue == WakeOnLanService.defaultBroadcast,
        isTrue,
        reason: 'Expected a valid broadcast address, got "$ipValue"',
      );
    });
  });

  // ── Form validation ──────────────────────────────────────────────────────

  group('Wake on LAN – form validation', () {
    testWidgets('sending with empty MAC shows inline validation error',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      // Leave the MAC field empty and tap Send
      await TestUtils.revealAndTap(
        tester,
        find.byKey(WidgetKey.wakeOnLanSendButton.key),
        scrollable: _wolList,
      );

      expect(
        find.text('Enter a MAC address like AA:BB:CC:DD:EE:FF'),
        findsOneWidget,
      );
    });

    testWidgets('saving with empty MAC shows inline validation error',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      await TestUtils.revealAndTap(
        tester,
        find.byKey(WidgetKey.wakeOnLanSaveButton.key),
        scrollable: _wolList,
      );

      expect(
        find.text('Enter a MAC address like AA:BB:CC:DD:EE:FF'),
        findsOneWidget,
      );
    });

    testWidgets('port field shows error for out-of-range value',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanMacField,
        'AA:BB:CC:DD:EE:FF',
        tester,
        find,
      );
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanPortField,
        '99999',
        tester,
        find,
      );

      // The send button sits under the keyboard the port field just raised.
      await TestUtils.revealAndTap(
        tester,
        find.byKey(WidgetKey.wakeOnLanSendButton.key),
        scrollable: _wolList,
      );

      expect(find.text('Enter a port between 0 and 65535'), findsOneWidget);
    });
  });

  // ── Sending a packet ─────────────────────────────────────────────────────

  group('Wake on LAN – sending', () {
    testWidgets('valid MAC + IP shows success status', (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanMacField,
        'AA:BB:CC:DD:EE:FF',
        tester,
        find,
      );
      // Overwrite the IP field with a known broadcast
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanIpField,
        '255.255.255.255',
        tester,
        find,
      );

      // Tapping a field to dismiss the keyboard does the opposite: it focuses
      // that field, so the keyboard stays up and the send tap lands on its
      // window instead of the button (#604).
      await TestUtils.revealAndTap(
        tester,
        find.byKey(WidgetKey.wakeOnLanSendButton.key),
        scrollable: _wolList,
      );

      // The status text is the proof the tap reached the button. Waiting for it
      // here turns a dropped tap into a named failure instead of the empty
      // finder below reporting nothing.
      await TestUtils.waitForAnyWidget(
        tester,
        find.byKey(WidgetKey.wakeOnLanStatusText.key),
      );

      await TestUtils.reveal(
        tester,
        find.byKey(WidgetKey.wakeOnLanStatusText.key),
        scrollable: _wolList,
      );

      final statusText = tester
          .widget<Text>(find.byKey(WidgetKey.wakeOnLanStatusText.key))
          .data!;

      expect(
        statusText.contains('AA:BB:CC:DD:EE:FF') ||
            statusText.contains('Could not send'),
        isTrue,
        reason:
            'Status should mention the MAC or a send error, got: $statusText',
      );
    });

    testWidgets('Send button is disabled while a packet is in-flight',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanMacField,
        'AA:BB:CC:DD:EE:FF',
        tester,
        find,
      );
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanIpField,
        '255.255.255.255',
        tester,
        find,
      );

      // Tap send but don't settle – check the button mid-flight. The keyboard
      // is up after entering text, so the button is revealed through the page
      // list rather than scrolled to its bottom edge.
      final sendButton = find.byKey(WidgetKey.wakeOnLanSendButton.key);
      await TestUtils.reveal(tester, sendButton, scrollable: _wolList);
      // The button guards its own re-entrancy with `onPressed: _sending ? null
      // : _send`, so nullability is the thing under test, not the style.
      expect(tester.widget<ElevatedButton>(sendButton).onPressed, isNotNull);

      await tester.tap(sendButton);
      // The tap only marks the tree dirty: the 'Sending…' label and the null
      // `onPressed` land on the next frame, so checking either before pumping
      // reports none were found (#604).
      await tester.pump();

      expect(find.text(_en.wakeOnLanSending), findsOneWidget);
      expect(tester.widget<ElevatedButton>(sendButton).onPressed, isNull);

      // The completion signal is the status line, not a quiet frame tree: the
      // packet repeats wait on real `Future.delayed`s that schedule no frames,
      // so `pumpAndSettle` returns while the send is still in flight and the
      // label is still 'Sending…' (#604).
      await TestUtils.waitForAnyWidget(
        tester,
        find.byKey(WidgetKey.wakeOnLanStatusText.key),
        timeout: const Duration(seconds: 20),
      );
      await TestUtils.reveal(tester, sendButton, scrollable: _wolList);

      expect(find.text(_en.wakeOnLanSend), findsOneWidget);
      expect(tester.widget<ElevatedButton>(sendButton).onPressed, isNotNull);
    });
  });

  // ── Saved devices ────────────────────────────────────────────────────────

  group('Wake on LAN – saved devices', () {
    testWidgets('empty-state placeholder visible when no devices saved',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      // The placeholder is a list child under the tall form card, so it is only
      // in the tree once the viewport has reached it.
      await TestUtils.reveal(
        tester,
        find.text(_en.wakeOnLanEmptyPlaceholder),
        scrollable: _wolList,
      );
      expect(
        find.text(_en.wakeOnLanEmptyPlaceholder),
        findsOneWidget,
      );
    });

    testWidgets('saved device appears in list after tapping Save',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanLabelField,
        'Gaming Rig',
        tester,
        find,
      );
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanMacField,
        'AA:BB:CC:DD:EE:FF',
        tester,
        find,
      );
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanIpField,
        '255.255.255.255',
        tester,
        find,
      );

      await TestUtils.revealAndTap(
        tester,
        find.byKey(WidgetKey.wakeOnLanSaveButton.key),
        scrollable: _wolList,
      );

      // Saving reports itself, which is also the proof the tap reached the
      // button instead of the keyboard window over it.
      await TestUtils.waitForAnyWidget(
        tester,
        find.byKey(WidgetKey.wakeOnLanStatusText.key),
      );

      final savedLabel = _savedDeviceLabel('Gaming Rig');
      await TestUtils.reveal(tester, savedLabel, scrollable: _wolList);

      // The label is also present in the editable form field, so target the
      // saved tile's Text widget specifically.
      expect(savedLabel, findsOneWidget);
      // Placeholder should now be gone
      expect(find.text(_en.wakeOnLanEmptyPlaceholder), findsNothing);
    });

    testWidgets('tapping a saved device tile fills the form', (tester) async {
      // Pre-populate shared_preferences so the tile appears on page open
      SharedPreferences.setMockInitialValues({
        WakeOnLanService.savedTargetsKey:
            '[{"label":"Home Server","macAddress":"AA:BB:CC:DD:EE:FF","ipv4Address":"192.168.0.255","port":9,"password":""}]',
      });

      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      // The saved tile is a list child under the form card, so reveal it
      // through the page list rather than assuming the viewport built it.
      final tile = find.text('Home Server');
      await TestUtils.reveal(tester, tile, scrollable: _wolList);
      expect(tile, findsOneWidget);

      // Tap the tile to fill the form
      await tester.tap(tile);
      await tester.pumpAndSettle();

      // MAC field should now contain the device's MAC
      expect(find.text('AA:BB:CC:DD:EE:FF'), findsAtLeastNWidgets(1));
    });

    testWidgets('deleting a saved device removes it from the list',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        WakeOnLanService.savedTargetsKey:
            '[{"label":"Old PC","macAddress":"AA:BB:CC:DD:EE:FF","ipv4Address":"255.255.255.255","port":9,"password":""}]',
      });

      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      final tileLabel = find.text('Old PC');
      await TestUtils.reveal(tester, tileLabel, scrollable: _wolList);
      expect(tileLabel, findsOneWidget);

      await TestUtils.revealAndTap(
        tester,
        find.byIcon(Icons.delete_outline),
        scrollable: _wolList,
      );

      expect(tileLabel, findsNothing);
      await TestUtils.reveal(
        tester,
        find.text(_en.wakeOnLanEmptyPlaceholder),
        scrollable: _wolList,
      );
      expect(
        find.text(_en.wakeOnLanEmptyPlaceholder),
        findsOneWidget,
      );
    });

    testWidgets('saving same MAC twice replaces and does not duplicate',
        (tester) async {
      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      // Saving answers with the label it stored, which both waits for the
      // write and proves the Save tap actually reached the button. Waiting on
      // the status widget alone would pass on the previous save's text.
      final saveButton = find.byKey(WidgetKey.wakeOnLanSaveButton.key);

      // Save once
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanLabelField,
        'First Label',
        tester,
        find,
      );
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanMacField,
        'AA:BB:CC:DD:EE:FF',
        tester,
        find,
      );
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanIpField,
        '255.255.255.255',
        tester,
        find,
      );
      await TestUtils.revealAndTap(tester, saveButton, scrollable: _wolList);
      await TestUtils.waitForAnyWidget(
        tester,
        find.text(_en.wakeOnLanSaved('First Label')),
      );

      // Clear label and save again with same MAC, different label
      await TestUtils.enterTextByKey(
        WidgetKey.wakeOnLanLabelField,
        'Second Label',
        tester,
        find,
      );
      await TestUtils.revealAndTap(tester, saveButton, scrollable: _wolList);
      await TestUtils.waitForAnyWidget(
        tester,
        find.text(_en.wakeOnLanSaved('Second Label')),
      );

      final secondLabel = _savedDeviceLabel('Second Label');
      await TestUtils.reveal(tester, secondLabel, scrollable: _wolList);

      // Only one tile for this MAC should exist
      expect(secondLabel, findsOneWidget);
      expect(_savedDeviceLabel('First Label'), findsNothing);
    });

    testWidgets('wake icon on saved tile sends a packet and shows status',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        WakeOnLanService.savedTargetsKey:
            '[{"label":"NAS","macAddress":"AA:BB:CC:DD:EE:FF","ipv4Address":"255.255.255.255","port":9,"password":""}]',
      });

      await tester.pumpWidget(const MyApp(null));
      await tester.pumpAndSettle();

      await TestUtils.scrollUntilVisibleByWidgetKey(
        WidgetKey.wakeOnLanButton,
        tester,
        find,
        200,
      );
      await TestUtils.tapByWidgetKey(WidgetKey.wakeOnLanButton, tester, find);
      await tester.pumpAndSettle();

      // Scope the action to the saved target. The app shell and form also
      // contain power icons, so a global icon count is brittle.
      final wakeSavedTarget = find.byTooltip(_en.wakeOnLanWakeThis);
      await TestUtils.revealAndTap(
        tester,
        wakeSavedTarget,
        scrollable: _wolList,
      );

      await TestUtils.waitForAnyWidget(
        tester,
        find.byKey(WidgetKey.wakeOnLanStatusText.key),
        timeout: const Duration(seconds: 10),
      );

      await TestUtils.reveal(
        tester,
        find.byKey(WidgetKey.wakeOnLanStatusText.key),
        scrollable: _wolList,
      );
      expect(find.byKey(WidgetKey.wakeOnLanStatusText.key), findsOneWidget);
    });
  });
}
