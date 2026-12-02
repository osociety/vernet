---
name: vernet-testing
description: Write and run Vernet tests across unit, widget and integration layers. Use when adding or fixing tests under test/ or integration_test/, testing the scan report feature, seeding drift data, checking phone and desktop layouts, or debugging CI failures on Windows.
---

# Vernet Testing

## Overview

Vernet has three test layers. Choose the cheapest layer that can prove the
behavior, mirror the source path, and keep platform-specific guards in mind.

| Layer | Location | Runner |
| --- | --- | --- |
| Unit (bloc, service, repository) | `test/` mirroring `lib/` | `flutter test` |
| Widget (pages, responsive layouts) | `test/pages/...` | `flutter test` |
| Integration (app flows on a device) | `integration_test/` | `flutter test integration_test -d macos` |

## Unit and widget tests

- Mirror the `lib/` path: `test/repository/scan_repository_test.dart`,
  `test/pages/host_scan_page/scan_history_page_test.dart`.
- Drift repository tests use `AppDatabase(NativeDatabase.memory())` and an
  `_InMemoryDatabaseService implements DatabaseService<AppDatabase>`; close the
  database in `tearDown`.
- A widget that watches a drift query leaves a zero-duration timer behind when
  its subscription is cancelled during teardown, and the binding then fails the
  test with "A Timer is still pending". End those tests with
  `await tester.pumpWidget(const SizedBox.shrink());` followed by
  `await tester.pump(const Duration(seconds: 5));`; a bare `pump()` does not run
  a zero-duration timer, and the five seconds also expire any snackbar timer.
- A test that drives a page from a `StreamController` must not `await
  controller.close()`, and `addTearDown(controller.close)` must not await it
  either. In fake async the done event is only delivered on a pump, so the
  future never completes and the test hangs until the 10-minute timeout. Close
  with `unawaited(controller.close())`, `pump()` once or twice, and give the
  teardown a void closure.
- Widget tests wrap pages with `wrapWithDarkThemeProvider` and pass repositories
  through the page constructor instead of `getIt` when the page supports it
  (`ScanHistoryPage`, `ScanDetailPage`). `AdaptiveDialog` reads
  `DarkThemeProvider`, so any page test that opens one needs the wrapper too.
- Do not call `pumpAndSettle` while an indeterminate `CircularProgressIndicator`
  is mounted; it never settles. Use a resolved fake, bounded `pump` calls, or
  test the bloc separately.
- Check both widths: `390x844` for phone and at least `1280x1000` for desktop.
  Set `tester.view.physicalSize` with `devicePixelRatio = 1` and reset it in
  `addTearDown`. Flutter reports `RenderFlex overflowed` automatically, so keep
  chips and status labels on `Flexible` + ellipsis.
- To prove a page clears the Android system bars, use `fakeSystemBarInsets` and
  `safeBottom` from `test/helpers/test_helpers.dart`. `tester.view.padding` is
  physical, so the helper takes logical pixels and scales them by the current
  `devicePixelRatio`; asserting against unscaled padding passes by accident.
- Assert ordering with `tester.getTopLeft(...).dy`, but re-measure after a
  reload; a stale Y from before a refresh compares against the wrong row.

## Integration tests

Everything runs through one entry point: `integration_test/app_test.dart`. Each
nested suite lives in its own file **without** the `_test.dart` suffix, exposes
`void main()`, and is imported and called from `app_test.dart`. This prevents
one app launch per file, which fails on macOS.

```dart
// integration_test/<feature>/<feature>.dart
void main() {
  globals.testingActive = true;
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  ...
}
```

Setup per suite:

```dart
setUpAll(() async {
  NotificationService.skipPermissionRequests = true;
  if (!getIt.isRegistered<DatabaseService<AppDatabase>>()) {
    configureDependencies(Env.test);
    await configureNetworkToolsFlutter((await getApplicationDocumentsDirectory()).path);
  }
});

setUp(() async {
  globals.testingActive = true;
  SharedPreferences.setMockInitialValues({});
  AppSettings.instance.resetForTesting();
  TestUtils.configureAndroidChannelMocks();
  await clearDatabase(); // integration_test/wifi_test/wifi_test_runner.dart
});
```

- Seed deterministic data through `getIt<ScanRepository>()` and
  `getIt<DeviceRepository>()`; pre-set ids so device rows link to scans.
- Wait for widgets with `TestUtils.waitForWidget` / `waitForAnyWidget`, not
  fixed sleeps. A control disabled until an async read completes still matches
  its finder, so tapping it silently does nothing: wait for its enabled state
  with a `byWidgetPredicate` on `onPressed`, not a guessed number of pumps. On
  macOS the dashboard's Wi-Fi read runs `system_profiler` and routinely
  outlasts a second.
- Enter text with `TestUtils.enterTextByKey`, never a bare `tester.enterText`.
  The latter injects a fake `TextInputClient.updateEditingState`; on a device
  the real IME is attached to the same field and can answer afterwards with its
  own (empty) value, so the field ends up blank with no error raised and a
  later assertion fails somewhere unrelated. The helper reads the controller
  back and re-injects.
- Reveal lower-screen widgets with `TestUtils.reveal` / `revealAndTap` and the
  page's keyed scroll list, not `tester.ensureVisible(finder)`. A `ListView`
  child past the cache extent has no element yet, which `ensureVisible` answers
  with `Bad state: No element`; and it scrolls to the viewport edge, which on
  Android is inside the keyboard window — the integration view reports zero
  `MediaQuery.viewInsets`, so nothing resizes away from it and the tap after it
  is silently dropped.
- Name the pane when a page shares a `Scrollable` with the shell.
  `scrollUntilVisibleByWidgetKey` falls back to the first `Scrollable` in the
  tree, which on a desktop window is the sidebar, so it burns its drags without
  building the target and ends in `Bad state: No element` — seen when #553's
  appearance rows pushed the updates tile past the cache extent. Use
  `TestUtils.revealWithin(tester, target, within: find.byType(SettingsCategoryPage))`.
- A tap's `setState` lands on the *next* frame. Assert the label or style a tap
  changes only after a `tester.pump()`; checking in the same turn as the tap
  reports the old widget tree and looks like a dropped tap.
- Drive the real app: `await tester.pumpWidget(const MyApp(true))`, navigate
  through home and app bars. Do not pump pages directly unless the suite is
  specifically about that page.
- For real scan flows, poll `getCurrentScanId()` and
  `ScanRepository.get(id)` until `onGoing == false`, then continue. Print and
  return early when the environment cannot scan so CI does not hang.
- A suite that injects a fake scanner (camera detection, home page) never
  executes `DeviceScannerService._scanDevicePorts`. When a change touches the
  host-scan enrichment, run the live suite with coverage as well:
  `flutter test integration_test/wifi_test/wifi_test_runner.dart --coverage -d macos`.
- An early return skips only the current run. When a production fix makes that
  flow run, everything past the guard executes for the first time, and a
  failure there is usually a latent test bug, not a regression from the fix.
  Check this before diagnosing a new CI failure.
- Runner subnets differ, so "passed on macOS" is weak evidence: the macOS
  runner is on `192.168.0.x` and a real scan finds nothing, while Linux and
  Windows sit on `10.1.0.0/24` and find devices. A test that branches on
  `deviceCount > 0` can only fail on the latter.
- Text assertions are locale-dependent and the legs do not agree. gen-l10n
  emits `supportedLocales` in ARB filename order, so `de` is first, and a
  runner whose system language the app does not ship renders German unless the
  entry point resolves it. That is why `integration_test/app_test.dart` pins
  `localesTestValue` to `Locale('en')`.
  Reproduce such a divergence with `tester.platformDispatcher.localesTestValue`:
  it drives the widget tree, because `LocalizationsResolver` reads
  `WidgetsBinding.instance.platformDispatcher.locales` and consults
  `localeListResolutionCallback` before falling back to
  `supportedLocales.first`. It does **not** reach
  `ui.PlatformDispatcher.instance.locales`, which `systemDefaultLocale()` and
  therefore `appStrings()` read — `dart:ui` exposes that as a getter over a
  private final, so no test can set it. A fallback fix made behind that read
  looks green while testing nothing; keep the rule in a pure function
  (`resolveSystemLocale` in `lib/utils/app_strings.dart`) and unit-test it, and
  prove the widget case by deleting the fix and watching it fail.
  `flutter test` never shows a host-locale divergence on its own, because the
  unit runner ignores the host locale.
- Do not assert a widget type the page swaps by width. `ScanDetailPage` renders
  `_DesktopDeviceRow` at >=900px and `AdaptiveListTile` below; assert on text
  both layouts show, such as the device address or make.
- When a branch cannot be reached locally, force it once (seed devices for the
  live `scan.id`), then revert. Confirm the negative control as well: the old
  assertion must fail with the same error CI reported.
- Always clear the database in `setUp` and `tearDown`; suites share one app
  process and one database file.
- A pushed route does not unmount the page below it, so a text on both pages
  matches twice. Scope page-level finders with
  `find.descendant(of: find.byType(ThePage), matching: ...)`; this is how a
  device's host make on the scan report collided with the same name on the
  health report pushed over it.
- Health reports have no foreign key to scans, so `clearDatabase()` leaves
  their snapshots behind. Delete `database.healthReport` as well, or a later
  suite's trend compares against a report it never seeded.

The scan report suite is the reference implementation:
`integration_test/scan_report/scan_report.dart` covers empty history, desktop
table, phone cards, report navigation, in-progress and zero-device reports, and
a live scan end to end. `integration_test/scan_insights/scan_insights.dart`
covers the scan-insight surfaces: port findings on the device page, risk tiers
next to the report rows, the health report's grade, sections, trend and copy
action, and the score's vulnerabilities dimension before and after a rescan.

## Windows and test-mode guards

- `NotificationService.showNotificationWithActions` returns early when
  `globals.testingActive` is true, and on Windows unless
  `NotificationService.debugIgnorePlatformCheck` is true. Unit tests that
  verify the plugin call must set the flag in `setUp` and reset it in
  `tearDown`.
- Integration suites set `globals.testingActive = true` and
  `NotificationService.skipPermissionRequests = true`; never rely on real
  notification delivery.
- Mock `permission_handler`, `package_info_plus` and local notifications
  through `TestUtils.configureAndroidChannelMocks()`. Its `network_info_plus`
  channel mock reaches only Android, iOS and macOS: Linux and Windows register
  a pure-Dart `NetworkInfoPlatform` that never touches the channel. A suite
  whose subject reads Wi-Fi state (gateway, IP) must also set
  `NetworkInfoPlatform.instance` to a stub and restore the original in
  teardown — `integration_test/home_page/home_page.dart` and
  `integration_test/camera_detection/camera_detection.dart` do. Without it the
  desktop legs see no gateway, derive an empty scan subnet and fail an
  assertion that passes on macOS.

## Commands

```bash
dart format <files you touched>        # never format the whole repo
dart analyze                           # or Dart MCP analyze_files
flutter test test/pages/<feature>      # focused unit/widget tests
flutter test                           # full unit suite
flutter test integration_test/scan_report/scan_report.dart -d macos
flutter test integration_test/app_test.dart -d macos  # all suites
```

**Iterative test fixing:** When debugging failing tests, run only the failing test file in isolation — not the full suite. The full suite takes 5+ minutes on a real device; a focused run takes seconds. Fix, re-run the focused file, repeat. Run the full suite once at the end as final confirmation.

Use the Dart MCP `analyze_files` tool for fast static checks and keep its output
clean before reporting done. GitHub MCP is available for PR and CI log
inspection, and browser-use for verifying UI behavior when a desktop device is
available. Do not pipe long `flutter test` runs through `tail` when you need the
exit code; it masks failures.

On macOS, keep the `vernet.app` window frontmost while a device suite runs. An
occluded window starves frames, and the live binding blocks every `pump()` on a
real frame, so the suite crawls to roughly one test per five minutes at ~0% CPU
and looks like a hang. The `expanded` reporter also repeats each test name at
start and completion, which reads as a loop but is not one. `open -a
build/macos/Build/Products/Debug/Vernet.app` can return 1 without helping; when
the log has not advanced a test in minutes, activate through System Events
instead: `osascript -e 'tell application "System Events" to set frontmost of
first process whose name contains "Vernet" to true'`. A run stuck 16 minutes on
its first test completed that test within seconds of this on 2026-11-29.

## Definition of done

- [ ] Behavior is tested at the cheapest valid layer.
- [ ] Test files mirror `lib/` and unit/widget tests pass.
- [ ] New integration suite is imported into `integration_test/app_test.dart`.
- [ ] Phone (390px) and desktop (900px+) layouts are covered where UI changed.
- [ ] Tests seed and clear drift data through repositories.
- [ ] Windows-safe notification flags are set in notification tests.
- [ ] `dart analyze` and `flutter test` are clean.
