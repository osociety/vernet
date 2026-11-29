import 'dart:async';

import 'package:flutter/material.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/helper/utils_helper.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/l10n/app_localizations.dart';
import 'package:vernet/models/camera_detection.dart';
import 'package:vernet/models/wifi_info.dart';
import 'package:vernet/pages/device_detail_page/device_detail_page.dart';
import 'package:vernet/repository/camera_detection_dismissal_repository.dart';
import 'package:vernet/services/impls/device_scanner_service.dart';
import 'package:vernet/services/network_analysis/camera_detector.dart';
import 'package:vernet/services/network_analysis/port_risk_analyzer.dart';
import 'package:vernet/ui/adaptive/adaptive_dialog.dart';
import 'package:vernet/ui/adaptive/adaptive_dialog_action.dart';
import 'package:vernet/ui/semantic_colors.dart';
import 'package:vernet/utils/device_util.dart';
import 'package:vernet/utils/localization.dart';
import 'package:vernet/values/keys.dart';

/// Starts the host scan the camera page reuses.
typedef CameraScanStarter = Stream<DeviceData> Function(
  String subnet,
  String ip,
  String gatewayIp, {
  void Function(double progress)? onProgress,
});

/// A focused pass over the local network that lists the devices whose
/// manufacturer, ports or name look like a camera.
class CameraDetectionPage extends StatefulWidget {
  const CameraDetectionPage({
    super.key,
    required this.wifiInfo,
    this.scanStarter,
    this.dismissals,
  });

  final WifiInfo wifiInfo;

  /// Injectable for tests; the page otherwise runs the real host scan.
  final CameraScanStarter? scanStarter;

  final CameraDetectionDismissalRepository? dismissals;

  static ValueKey<String> tileKey(DeviceData device) =>
      ValueKey('cameraDetectionTile-${device.internetAddress}');

  static ValueKey<String> dismissKey(DeviceData device) =>
      ValueKey('cameraDetectionDismiss-${device.internetAddress}');

  static ValueKey<String> blockHelpKey(DeviceData device) =>
      ValueKey('cameraDetectionBlockHelp-${device.internetAddress}');

  @override
  State<CameraDetectionPage> createState() => _CameraDetectionPageState();
}

class _CameraDetectionPageState extends State<CameraDetectionPage> {
  final Map<int, DeviceData> _devices = {};
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  late final CameraDetectionDismissalRepository _dismissals;
  CameraScanStarter? _scanStarter;
  StreamSubscription<DeviceData>? _subscription;
  Timer? _refreshTimer;
  Set<String> _dismissed = const {};
  bool _scanning = false;
  bool _failed = false;
  int _scanGeneration = 0;

  @override
  void initState() {
    super.initState();
    _dismissals = widget.dismissals ?? CameraDetectionDismissalRepository();
    _scanStarter = widget.scanStarter;
    if (_scanStarter == null && getIt.isRegistered<DeviceScannerService>()) {
      _scanStarter = getIt<DeviceScannerService>().startNewScan;
    }
    unawaited(_loadDismissals());
    WidgetsBinding.instance.addPostFrameCallback((_) => _startScan());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _subscription?.cancel();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _loadDismissals() async {
    final dismissed = await _dismissals.load();
    if (!mounted) return;
    setState(() => _dismissed = dismissed);
  }

  void _scheduleRefresh() {
    _refreshTimer ??= Timer(const Duration(milliseconds: 250), () {
      _refreshTimer = null;
      if (mounted) setState(() {});
    });
  }

  void _startScan() {
    if (!mounted) return;
    final starter = _scanStarter;
    if (starter == null) {
      setState(() {
        _scanning = false;
        _failed = true;
      });
      return;
    }

    final generation = ++_scanGeneration;
    unawaited(_subscription?.cancel());
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _devices.clear();
    _progress.value = 0;
    setState(() {
      _scanning = true;
      _failed = false;
    });

    final wifi = widget.wifiInfo;
    _subscription = starter(
      wifi.subnet,
      wifi.ip,
      wifi.scanSubnet,
      onProgress: (progress) {
        if (generation == _scanGeneration) _progress.value = progress;
      },
    ).listen(
      (device) {
        if (generation != _scanGeneration) return;
        _devices[device.id] = device;
        _scheduleRefresh();
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Camera scan failed: $error');
        if (generation != _scanGeneration) return;
        setState(() {
          _scanning = false;
          _failed = true;
        });
      },
      onDone: () {
        if (generation != _scanGeneration) return;
        _refreshTimer?.cancel();
        _refreshTimer = null;
        _progress.value = 100;
        setState(() => _scanning = false);
      },
    );
  }

  List<CameraDetection> get _detections {
    final visible = _devices.values.where(
      (device) =>
          !CameraDetectionDismissalRepository.isDismissed(device, _dismissed),
    );
    return CameraDetector.detect(visible);
  }

  Future<void> _dismiss(DeviceData device) async {
    final dismissed = await _dismissals.dismiss(device);
    if (!mounted) return;
    setState(() => _dismissed = dismissed);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.l10n.cameraDetectionDismissed),
          action: SnackBarAction(
            label: context.l10n.cameraDetectionUndo,
            onPressed: () => unawaited(_restore(device)),
          ),
        ),
      );
  }

  Future<void> _restore(DeviceData device) async {
    final dismissed = await _dismissals.restore(device);
    if (!mounted) return;
    setState(() => _dismissed = dismissed);
  }

  void _openDetails(DeviceData device) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DeviceDetailPage(device: device),
      ),
    );
  }

  Future<void> _showBlockingHelp(CameraDetection detection) {
    final l10n = context.l10n;
    final gateway = widget.wifiInfo.gatewayIp.trim();
    final routerUrl = gateway.isEmpty ? null : 'http://$gateway';
    return showAdaptiveDialog(
      context: context,
      builder: (dialogContext) => AdaptiveDialog(
        title: Text(l10n.cameraBlockTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.cameraBlockIntro),
              const SizedBox(height: 12),
              _Step(number: 1, text: l10n.cameraBlockStepOpenRouter),
              _Step(number: 2, text: l10n.cameraBlockStepFindList),
              _Step(number: 3, text: l10n.cameraBlockStepMatchDevice),
              _Step(number: 4, text: l10n.cameraBlockStepPause),
              _Step(number: 5, text: l10n.cameraBlockStepNotYours),
            ],
          ),
        ),
        actions: [
          if (routerUrl != null)
            AdaptiveDialogAction(
              child: Text(l10n.cameraBlockOpenRouter),
              onPressed: () {
                Navigator.pop(dialogContext);
                unawaited(launchURLWithWarning(context, routerUrl));
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detections = _detections;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.cameraDetectionTitle),
        actions: [
          IconButton(
            key: WidgetKey.cameraDetectionRescanButton.key,
            tooltip: l10n.cameraDetectionRescan,
            onPressed: _scanning ? null : _startScan,
            icon: const Icon(Icons.replay),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _DisclaimerCard(text: l10n.cameraDetectionDisclaimer),
            const SizedBox(height: 12),
            if (_failed) ...[
              _MessageCard(
                icon: Icons.error_outline,
                title: l10n.cameraDetectionScanFailed,
                action: FilledButton.icon(
                  onPressed: _startScan,
                  icon: const Icon(Icons.replay),
                  label: Text(l10n.cameraDetectionRescan),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_scanning) ...[
              _ScanProgressCard(progress: _progress),
              const SizedBox(height: 12),
            ],
            if (detections.isNotEmpty) ...[
              _ResultsHeader(
                label: _scanning
                    ? _soFarLabel(l10n, detections.length)
                    : _resultsLabel(l10n, detections.length),
              ),
              const SizedBox(height: 8),
              for (final detection in detections) ...[
                _CameraDetectionCard(
                  detection: detection,
                  onTap: () => _openDetails(detection.device),
                  onBlockHelp: () => unawaited(_showBlockingHelp(detection)),
                  onDismiss: () => unawaited(_dismiss(detection.device)),
                ),
                const SizedBox(height: 10),
              ],
            ],
            if (!_scanning && !_failed && detections.isEmpty)
              _MessageCard(
                icon: Icons.videocam_off_outlined,
                title: l10n.cameraDetectionNoCameras,
                body: l10n.cameraDetectionNoCamerasHint,
                action: FilledButton.icon(
                  onPressed: _startScan,
                  icon: const Icon(Icons.replay),
                  label: Text(l10n.cameraDetectionRescan),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _resultsLabel(AppLocalizations l10n, int count) => count == 1
      ? l10n.cameraDetectionResultsOne
      : l10n.cameraDetectionResultsMany('$count');

  String _soFarLabel(AppLocalizations l10n, int count) => count == 1
      ? l10n.cameraDetectionFoundSoFarOne
      : l10n.cameraDetectionFoundSoFarMany('$count');
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withAlpha(120)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.privacy_tip_outlined, size: 20, color: colors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanProgressCard extends StatelessWidget {
  const _ScanProgressCard({required this.progress});

  final ValueNotifier<double> progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, progress, _) {
            final percent = progress.clamp(0, 100).toDouble();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.cameraDetectionScanning,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: percent > 0 ? percent / 100 : null,
                  ),
                ),
                if (percent > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.cameraDetectionProgress('${percent.round()}'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, size: 32, color: colors.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class _CameraDetectionCard extends StatelessWidget {
  const _CameraDetectionCard({
    required this.detection,
    required this.onTap,
    required this.onBlockHelp,
    required this.onDismiss,
  });

  final CameraDetection detection;
  final VoidCallback onTap;
  final VoidCallback onBlockHelp;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final device = detection.device;
    final ports = PortRiskAnalyzer.parsePorts(device.openPorts)..sort();
    final name = DeviceUtil.makeLabel(l10n, DeviceUtil.getDeviceMake(device)) ??
        l10n.unknownDevice;
    final mac = device.macAddress?.trim() ?? '';

    return Card(
      key: CameraDetectionPage.tileKey(device),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.videocam_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      CameraConfidenceChip(confidence: detection.confidence),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    mac.isEmpty
                        ? device.internetAddress
                        : '${device.internetAddress} · $mac',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  if (detection.manufacturer != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      l10n.cameraManufacturer(detection.manufacturer!),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (ports.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      l10n.cameraOpenPorts(
                        ports.map((port) => '$port').join(', '),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final signal in detection.signals)
                        _SignalChip(label: _signalLabel(l10n, signal)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  key: CameraDetectionPage.blockHelpKey(device),
                  onPressed: onBlockHelp,
                  icon: const Icon(Icons.block, size: 18),
                  label: Text(l10n.cameraBlockButton),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  key: CameraDetectionPage.dismissKey(device),
                  onPressed: onDismiss,
                  icon: const Icon(Icons.not_interested, size: 18),
                  label: Text(l10n.cameraDetectionNotACamera),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _signalLabel(AppLocalizations l10n, CameraSignal signal) =>
      switch (signal) {
        CameraSignal.knownCameraVendor => l10n.cameraSignalVendor,
        CameraSignal.rtspPort => l10n.cameraSignalRtsp,
        CameraSignal.cameraServicePort => l10n.cameraSignalServicePort,
        CameraSignal.cameraName => l10n.cameraSignalName,
        CameraSignal.genericWebPort => l10n.cameraSignalWebPort,
      };
}

class CameraConfidenceChip extends StatelessWidget {
  const CameraConfidenceChip({super.key, required this.confidence});

  final CameraConfidence confidence;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (label, color) = switch (confidence) {
      CameraConfidence.high => (
          context.l10n.cameraConfidenceHigh,
          colors.critical
        ),
      CameraConfidence.medium => (
          context.l10n.cameraConfidenceMedium,
          colors.warning,
        ),
      CameraConfidence.low => (
          context.l10n.cameraConfidenceLow,
          colors.onSurfaceVariant,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withAlpha(120)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _SignalChip extends StatelessWidget {
  const _SignalChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
