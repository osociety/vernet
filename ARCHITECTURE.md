# Vernet Architecture Guide

## Project Overview

Vernet is a cross-platform network analysis application built with
Flutter. The application provides network utilities including device
discovery, port scanning, DNS lookup, and internet speed testing.

The application targets:

-   Android
-   iOS (coming soon)
-   Linux
-   macOS
-   Windows

All primary logic resides in the Flutter/Dart codebase inside `lib/`.

------------------------------------------------------------------------

# Architecture Style

The project follows a layered architecture commonly used in Flutter
applications.

Layers:

UI Layer ↓ Feature Layer ↓ Service Layer ↓ Network / System Utilities

Each layer depends only on the layer below it.

------------------------------------------------------------------------

# Repository Structure

root │ ├── android/ ├── ios/ ├── linux/ ├── macos/ ├── windows/ ├── web/

├── assets/

├── lib/ │ │ ├── main.dart │ │ │ ├── pages/ │ │ Feature screens for
each network tool │ │ │ ├── widgets/ │ │ Reusable UI components │ │ │
├── services/ │ │ Core networking functionality │ │ │ ├── models/ │ │
Data models used across the app │ │ │ ├── utils/ │ │ Helper functions
and utilities │ │ │ ├── providers/ │ │ Application state management │ │
│ └── routing/ │ Navigation configuration │ ├── test/ ├──
integration_test/ ├── scripts/ └── pubspec.yaml

------------------------------------------------------------------------

# Module Dependency Graph

pages ↓ widgets ↓ providers ↓ services ↓ utils ↓ models

Key rule:

UI components must not directly perform network operations. Networking
should always go through the `services` layer.

------------------------------------------------------------------------

# Feature Modules

Each network tool functions as a feature module.

Example feature structure:

lib/pages/host_scan_page/ lib/services/scanner_service.dart
lib/models/device.dart

Typical module responsibilities:

### Device Discovery

Detect devices on the local network.

Responsibilities:

-   subnet scanning
-   ping hosts
-   resolve device names
-   detect vendors

Service location:

lib/services/network_scanner/

------------------------------------------------------------------------

### Device Trust

Remember which discovered devices the user trusts and alert when an
untrusted one joins.

Responsibilities:

-   trust registry keyed by normalized MAC address, falling back to the
    IP address for devices that expose no MAC
-   first-scan baseline that trusts the devices already on the network,
    except cameras, which stay untrusted until the user trusts them by
    hand; auto-trusting new devices skips them for the same reason
-   ip-to-mac key migration when a later scan resolves the MAC
-   local notification when a scan finds a device outside the registry
-   security dimension of the network score deducts five points per
    untrusted device in the latest scan, capped at 25; the score's
    Vulnerabilities breakdown repeats the untrusted and unidentified
    counts as its Device trust factor without charging them twice
-   review, revoke, forget, and add-ahead-by-MAC from
    `lib/pages/trusted_devices_page.dart`

The registry is a drift table (`KnownDevice`), read through
`KnownDeviceRepository` and orchestrated by
`lib/services/device_trust_service.dart`. Scan results reach it from the
host scan BLoC and the home page startup scan; both call
`recordScan()`, which evaluates the batch, persists sightings, and raises
the notification.

------------------------------------------------------------------------

### Port Scanner

Scan TCP ports on a target host.

Responsibilities:

-   connection probing
-   open port detection
-   service identification

Service location:

lib/services/port_scanner/

------------------------------------------------------------------------

### Vulnerability Analysis

Turn the ports a scan already stored into local security findings.

Responsibilities:

-   offline rule table mapping well-known ports to a critical, warning
    or info finding, plus a hint for common alternate port numbers
-   per-device analysis that merges the stored `openPorts` with ports a
    quick scan found in the same visit
-   optional OpenSSH version read, only when port 22 is known open and
    only from the device detail page
-   no request leaves the device to decide what an open port means

Service location:

lib/services/network_analysis/

Findings are `NetworkFinding` values in `lib/models/network_finding.dart`
and render through `lib/ui/network_finding_tile.dart`. The device detail
page shows them in its security findings card. Host scans are LAN-only, so
SMB and NetBIOS are warnings rather than the critical they would be on an
internet-facing host; Telnet is critical everywhere.

Each finding also carries numbered remediation steps in the language the
analyzer ran in, and a row unfolds into them. The steps reuse the same ARB
messages as the report, and the row links to the gateway's admin page for
the fixes that live in the router. A done toggle records progress in
`lib/repository/finding_remediation_repository.dart`: SharedPreferences
keyed by address, finding code and port, and a mark only counts while it is
newer than the scan on screen, so a later scan that still reports the issue
reopens it.

------------------------------------------------------------------------

### Device Risk

Sort each discovered device into the Low, Medium and High tiers its chip
shows.

Responsibilities:

-   low: a known device type, standard ports only
-   medium: unknown device type, alternate-service ports or ports no
    local table can name
-   high: a critical or warning finding, a globally administered MAC whose
    OUI resolved no vendor, or a device absent from at least half the scans
    that ran while it was known
-   one chip on the live scan row, the report rows and the device detail
    header

Service location:

lib/services/network_analysis/device_risk_analyzer.dart (pure per-device
assessment) and `device_risk_service.dart` (adds the scan-history signal).

`DeviceRiskService` reads the stored device rows and scans once per report
page. Live scan rows call the analyzer directly and show their tier without
the history flag, because their scan is still running. Locally administered
MACs are exempt from the unrecognized-vendor rule: phones rotate them by
design, so an unmatched OUI says nothing there. The model lives in
`lib/models/device_risk.dart` and renders through
`lib/ui/device_risk_chip.dart`, using the green, amber and red semantic
colors.

------------------------------------------------------------------------

### Camera Detection

List the devices on the local network that may be IP cameras, with the
evidence behind each guess.

Responsibilities:

-   a dedicated scan from the Wi-Fi panel on the home dashboard, reusing
    the host scan so vendor, names and open ports are already resolved;
    the background port enrichment probes the camera ports as well
    (`CameraDetector.probePorts`), otherwise a camera that only answers on
    RTSP or its firmware port looks like a host with no services
-   offline heuristics only: curated camera-vendor OUIs and vendor-name
    keywords, RTSP ports (554, 8554, 10554), camera service ports
    (1935, 8000, 37777, 34567, 8899), camera web ports (80, 443, 5000,
    5001, 8080, 8081, 8443), camera-like hostnames and brand, P2P-module
    and chip tokens (`esp`, `tuya`, `v380`, `yoosee`, `tutk`, `kalay`), and
    a device that only exposes a web interface and could not be typed as
    any known class as the weakest signal
-   the host scan types a device with an RTSP or camera service port as
    `Camera`, which the device list and detail page translate like the
    other inferred types; when the network reported no name, the inferred
    type replaces the scan's `Generic Device` placeholder as the name
-   confidence from weighted signals — high at 4, medium at 2, low below
    that — so a vendor match alone outranks a generic web port, and a
    device matched only by its web interface never reads as certain
-   the device running the app and the gateway are excluded, because both
    always expose a web interface
-   the device list's type tabs reuse the same detector, so the Cameras tab
    and the dedicated page group a host the same way
-   tap-through to the device detail page for the port scan, a
    router-blocking guide with numbered steps and a link to the gateway
    admin page, and a "Not a camera" mark that hides the device from
    later scans
-   a legal note that the scan stays on the user's own network and never
    touches a camera's video stream

Service location:

lib/services/network_analysis/camera_detector.dart (pure, no I/O), with
the model in `lib/models/camera_detection.dart` and the page in
`lib/pages/camera_detection/camera_detection_page.dart`. Dismissals live
in `lib/repository/camera_detection_dismissal_repository.dart`, keyed by
both the normalized MAC and the address so a DHCP change keeps the mark.

------------------------------------------------------------------------

### Network Health Report

Turn one scan's findings into a graded, full-page report.

Scoring is a product baseline:

-   score starts at 100 and subtracts 25 per critical finding, 10 per
    warning, 3 per info, 10 per high-risk device and 3 per medium-risk
    device, clamped at 0
-   grades: A 90+, B 80+, C 70+, D 60+, F below 60
-   sections: critical issues, warnings, info, and a device summary
    counting each risk tier and naming the high-risk devices

Each scan's summary (score, grade, counts, scan start) is stored in the
`health_report` drift table. The report compares against the most recent
earlier scan that has a row; five points or more reads as improving or
degrading, anything smaller as stable.

The page rebuilds its finding lists from the scan's stored device rows, so
only the snapshot is persisted. The export is the report as text on the
clipboard, matching how the app copies other values.

Service location:

`lib/services/network_analysis/network_health_report_service.dart` builds
the report and saves the snapshot, `lib/repository/drift/health_report_repository.dart`
owns the table, and `lib/pages/health_report/network_health_report_page.dart`
renders it. The scan report opens the page from its app bar, and a finished
host scan stores its snapshot without waiting for the page.

------------------------------------------------------------------------

### Network Score

One 0-100 score across Security, Health, Reliability, Speed and
Vulnerabilities, shown on the home card and the detail page.

The Security and Vulnerabilities dimensions read a `NetworkScanAnalysis`
(`lib/models/network_scan_analysis.dart`) built from the latest scan's
device rows. The score service can also receive that analysis through the
BLoC: a finished host scan dispatches it after its trust pass, so the
verdicts it just stored are part of the score straight away.

-   Security subtracts 5 per unidentified device and 5 per untrusted
    device in the registry, the latter capped at 25
-   Vulnerabilities starts at 100 and subtracts 25 per critical finding,
    10 per warning and 3 per info, plus up to 20 for service hygiene: the
    share of exposed services that was flagged
-   findings are keyed by address and service, so two ports of the same
    service count once
-   the breakdown lists every flagged service with its deduction, the
    hygiene share, and the device-trust counts the Security dimension
    already charged

Because the dimensions are rebuilt from whatever the latest scan stored,
resolving an exposure raises the score on the next scan without extra
state. Service location: `lib/services/network_score_service.dart`; the
`NetworkScoreBloc` singleton lives under `lib/pages/network_score/bloc/`.

------------------------------------------------------------------------

### DNS Tools

Network lookup utilities.

Responsibilities:

-   DNS resolution
-   reverse DNS
-   IP information

Service location:

lib/services/dns_tools/

------------------------------------------------------------------------

### Wake on LAN

Send a magic packet to power on a device that supports Wake-on-LAN.

Responsibilities:

-   MAC and broadcast address validation
-   magic packet sending
-   saved device list

Service location:

lib/services/wake_on_lan_service.dart

------------------------------------------------------------------------

### Speed Test

Internet performance measurement.

Responsibilities:

-   latency measurement
-   download test
-   upload test

Service location:

lib/services/speedtest/

------------------------------------------------------------------------

# UI Architecture

The UI is composed of Flutter widgets organized by feature screens.

Flow:

main.dart → Home screen → Feature screens → Widgets

Reusable components include:

-   cards
-   lists
-   network result tables
-   input forms

All reusable components are located in:

lib/widgets/

## Responsive chrome

The shell (`TabBarPage`) branches at `TabBarPage.largeLayoutBreakpoint`
(600px): at or below it, it shows a drawer plus its own `AppBar` carrying the
destination's navigation label; above it, it shows the `SidebarX` rail and no
bar of its own.

-   A page hosted by the shell must not paint its own heading at any width.
    The highlighted sidebar row names the destination on desktop, and the
    shell's `AppBar` repeats it on a phone. Pages read
    `ShellChrome.inShell(context)` and pass `appBar: null` when it is true. A
    page pushed with `Navigator` has no `ShellChrome` ancestor, so the same
    expression keeps its own bar, title and back button.
-   An action that used to sit in a shell-hosted page's `AppBar` belongs in the
    page body (`ScanHistoryButton`, placed in the scan results header, is the
    existing example).
-   `AdaptiveListTile` renders `CupertinoListTile` on iOS/macOS and `ListTile`
    elsewhere, and aligns both on `ListTile`'s 16px leading edge so a mixed
    list keeps one column. Cupertino clamps `leading` to a square, so a wide
    leading such as a port number passes `leadingSize`.

## Localization

All user-facing text ships from `lib/l10n/app_<locale>.arb` through gen-l10n.
Widgets read it with `context.l10n`; services, blocs and notifications, which
have no `BuildContext`, read the same bundles through `appStrings()` in
`lib/utils/app_strings.dart`. Both live in `lib/utils/localization.dart`.

New copy enters as an English key in `app_en.arb`. Every shipped locale must
then carry the same key set (`test/l10n/arb_parity_test.dart`), and a value
still equal to English fails that locale's label gate
(`test/l10n/<language>_label_test.dart`) unless the term is allowlisted there,
so a locale with an untranslated string cannot ship. Thirty locales ship
besides English: German, Hindi, Spanish, Portuguese, French, Indonesian,
Russian, Chinese, Japanese, Arabic, Bengali, Marathi, Urdu, Italian, Dutch,
Polish, Turkish, Vietnamese, Korean, Thai, Ukrainian, Czech, Danish, Finnish,
Hebrew, Hungarian, Norwegian, Romanian, Slovak and Swedish — every Google Play
and Microsoft Store listing language, plus Bengali and Marathi. Arabic, Urdu
and Hebrew render right to left from the same widget tree.
`dart run scripts/localise/localise.dart` diffs the template against the
latest release tag and writes per-locale drafts under `lib/l10n/drafts/` —
gitignored, never compiled, and merged into the ARB files by a translator;
`.github/workflows/localise.yml` runs it on demand. The locale policy and the
reasoning behind the scripted workflow are in
`docs/adr/0001-translation-generation-workflow.md`.

Numbers a user reads go through `formatDecimal` and `formatDecimalRange` in
that file, not `toStringAsFixed`. They change only the decimal mark for the
active locale, keep the call site's digit count, units and spacing, and
deliberately skip digit grouping so English output stays byte-identical.

Machine-facing values — IP addresses, CIDR notation, MAC addresses, database
columns, JSON payloads and logs — never reach a number formatter, or a German
device would render `192.168.1.5` as `192,168,1,5`.
`test/utils/localization_test.dart` pins the separators, and the German render
cases on the home dashboard and the subnet calculator prove addresses survive
a localized screen.

------------------------------------------------------------------------

# State Management

State is managed per feature screen.

Possible patterns:

-   Provider
-   simple stateful widgets
-   scoped state management

State objects should remain independent from networking logic.

The appearance settings — theme, AMOLED surfaces, text size, compact mode and
high contrast — live in `lib/providers/dark_theme_provider.dart` and persist
through `lib/helper/dark_theme_preference.dart`. `MyApp` builds the theme with
`createSemanticTheme(..., amoled:, highContrast:, compact:)` and wraps the
navigator in a `MediaQuery` whose `ScaledTextScaler` multiplies the platform
accessibility scale, so the in-app text size composes with it instead of
replacing it.

------------------------------------------------------------------------

# Data Flow

Typical execution flow:

User action → UI screen → Provider / controller → Service layer →
Network utilities → Result returned to UI

Example:

Scan button → DeviceScannerScreen → NetworkScannerService → Ping / ARP
scan → List`<Device>`{=html}

------------------------------------------------------------------------

# Platform Integrations

Platform specific code exists in:

android/ ios/ linux/ macos/ windows/

These layers provide:

-   OS permissions
-   system networking commands
-   platform-specific capabilities

The Flutter layer interacts with these through plugins or platform
channels.

------------------------------------------------------------------------

# Testing Strategy

Two testing layers exist.

Unit Tests

test/

Integration Tests

integration_test/

Integration tests simulate full feature workflows.

Coverage folder

coverage/

Combined unit test file

coverage/lcov.info

------------------------------------------------------------------------

# Build and Distribution

The project supports building for multiple platforms using Flutter.

Example commands:

flutter build apk flutter build macos flutter build linux flutter build windows

Packaging scripts are located in:

scripts/installers/

## Build flavors

Android builds in three flavors (`dev`, `fdroid`, `store`). Only `store`
carries the proprietary SDKs, so the committed `pubspec.yaml` never
declares them and the ad-free builds stay F-Droid compliant:

-   `lib/values/build_flavor.dart` holds the const gates. A const
    comparison against `String.fromEnvironment` folds at compile time, so
    a flavor carries no dead branch in its AOT image.
-   `lib/store/` is the inert seam every call site uses. It compiles
    without an ad SDK and renders nothing.
-   `store_overlay/` holds the real AdMob and InAppReview
    implementations. `dart run scripts/build_store.dart` splices those
    files into `lib/store/`, adds the SDK dependencies to `pubspec.yaml`,
    builds the store bundle, then restores every touched file
    byte-for-byte. The overlay never reaches a commit.
-   Per-flavor manifest entries live in
    `android/app/src/<flavor>/AndroidManifest.xml`.

The release pipeline publishes from one build: `release-android` ships
the ad-free APKs, then builds the store bundle in the same job and
`publish-play-store` supplies it to Google Play, at the same stage as
`publish-snap` does for the Snap Store.

Windows follows the same shape: `release-windows` builds the x64 and ARM64
packages, `publish-windows` packs them into one `.msixbundle`, and
`publish-ms-store` hands that bundle to the live product through
`ms_store_release.yml`. That workflow publishes the Store listing too, in the
same submission: it uploads the package into a draft with `--noCommit`, overlays
`msstore/` onto a capture of that draft, and commits once. Listing text used to
follow the package in a second submission through `ms_store_metadata.yml`, which
could not work: `submission update` writes to the pending submission, and after
the release commits that submission is already in certification. The
`ms-store-publish` concurrency group now has a single writer, and the Store CLI
only updates a product that is already live, which is why the first publication
had to happen in Partner Center.

The listing is assembled rather than stored. `msstore/<locale>/` holds
one directory per language — `title.txt`, `description.txt`, `features.txt`,
`keywords.txt`, `release_notes.txt`, and `short_description.txt` when that
field is written — and `dart run scripts/ms_store_listing.dart` overlays those
files onto a fresh `msstore submission get` capture. Screenshots, packages,
markets and hardware come from the Store because nothing in git owns them; the
prose comes from git because that is where a rewrite gets reviewed. The same
script enforces the Store's per-field limits — the 21 keyword words one listing
may use, out of the 21 the whole submission shares, counted the way the server
counts them: hyphens split and repeats are not de-duplicated, so `Wi-Fi device
scanner` is four words. `msstore/keyword_locales.txt` names who spends that
budget, currently `en-us` alone, and the assembler publishes an empty list
everywhere else, because a field it leaves alone keeps the keywords the captured
draft already serves and those words are charged against the same 21. Reading
`KeywordsTotalCount` as a count of locales instead cost three refused releases,
the last one sending ten locales at 192 words. The script also repairs the
placeholder price a free product is captured with, and reports each field it
changes by size, so a public CI log shows what moved without copying the listing
into it.

The tree is named `msstore/` at the repository root rather than
`metadata/store/`, because F-Droid builds this same checkout and fdroidserver
scans `build/<package>/metadata/<locale>`, copying any text it finds there over
the listing it read from fastlane. A `metadata/` directory here would quietly
turn the Windows prose into the Android listing, whose summary limit is 80
characters, and `pending/` would arrive there as languages no store serves.

Store copy is gated on wording as well as size. `play_store_listing.dart` and
`ms_store_listing.dart` enforce each store's field limits and locale parity;
`check_store_claims.dart` reads the same two trees plus the snap description,
the README and the landing page, and refuses a sentence claiming the app free,
ad-free or free of tracking unless that sentence names the build the claim is
true of. A single unqualified line would be a false statement about the Play
bundle and an under-statement about F-Droid's, so the check is on placement,
which a script can decide, and not on truth, which it cannot. It runs in the
unit-test leg on every pull request, because a publish lane only reports the
problem after the copy is already live.

The Snap Store accepts one metadata set per snap, so the snap's only
per-locale surface is the launcher entry the shell renders.
`snap/gui/vernet.desktop` carries `GenericName[<locale>]` and
`Comment[<locale>]` for every UI locale, with the comment kept equal to that
language's Play short description; `test/scripts/snap_desktop_entry_test.dart`
holds the set and the copy in sync, and the Ubuntu unit leg runs
`desktop-file-validate` over the `${SNAP}`-expanded file. A change is visible
only after the next snap publish.

An update replaces the whole submission, so a locale that git does not declare
is carried through from the capture rather than dropped, and a locale in git
that the product does not serve is refused until it is enabled in Partner
Center — Store listing > Add/remove languages — with `--allow-new-locales`
saying that has happened. Listing text has no publish lane of its own any more:
a commit to `msstore/**` reaches shoppers with the next release, which is the
run that can put a package and its words into one submission. The checked-in
`metadata.json` capture this replaced went stale against the release that
followed it, and a run publishing a listing whose package set no longer matched
was a rollback waiting to happen.

The Android integration workflow runs the whole suite once per flavor as a
matrix. `flutter test --flavor` injects the same define a build does, which is
the only route to the gated branches: `--dart-define=FLUTTER_APP_FLAVOR` is
rejected as a reserved tool name, so unit tests can never reach them. A suite
that reaches flavor-gated UI has to read the gate constants instead of assuming
one flavor — `fdroid` has no update tile, and `store` prepends a banner row to
the host, port and DNS lists.

------------------------------------------------------------------------

# Design Principles

The repository follows these principles:

1.  Feature-based UI organization
2.  Service abstraction for networking
3.  Reusable widgets
4.  Minimal platform-specific logic
5.  Cross-platform compatibility

------------------------------------------------------------------------

# Rules for Contributors and AI Agents

When modifying this repository:

UI components → screens/ or widgets/

Networking functionality → services/

Data structures → models/

Helper utilities → utils/

User-visible numbers → `formatDecimal` in `lib/utils/localization.dart`;
IP addresses, CIDRs, MAC addresses, JSON and logs stay unformatted.

Avoid placing network logic inside UI code.

Always reuse existing services when implementing new network features.

------------------------------------------------------------------------

# Typical Modification Examples

Adding a new network tool:

1.  Create new screen in screens/
2.  Create service in services/
3.  Create models if necessary
4.  Connect UI to service

Fixing UI:

Modify widgets or screen components only.

Fixing network logic:

Modify service layer without touching UI where possible.
