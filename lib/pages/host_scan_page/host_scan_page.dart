import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:vernet/injection.dart';
import 'package:vernet/pages/host_scan_page/host_scan_bloc/host_scan_bloc.dart';
import 'package:vernet/pages/host_scan_page/widgets/host_scan_widget.dart';
import 'package:vernet/pages/host_scan_page/widgets/scan_history_button.dart';
import 'package:vernet/ui/adaptive/shell_chrome.dart';
import 'package:vernet/utils/localization.dart';

class HostScanPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // The shell names this destination through its sidebar (and its bar on a
    // phone), so the page skips its heading there; the results header carries
    // the history action when no bar exists. Pushed from the dashboard, the
    // page is outside the shell and keeps its own bar with the title.
    final hostedByShell = ShellChrome.inShell(context);
    return Scaffold(
      appBar: hostedByShell
          ? null
          : AppBar(
              title: Text(context.l10n.hostScanPageTitle),
              actions: const [ScanHistoryButton()],
            ),
      body: SafeArea(
          child: BlocProvider(
        create: (context) => getIt<HostScanBloc>(),
        child: _ScanStartGate(child: HostScanWidget()),
      )),
    );
  }
}

/// Starts the scan once the page transition has finished.
///
/// Scan startup (database write, network tools isolate, mDNS) costs several
/// frames; running it while the route animates makes the push stutter.
class _ScanStartGate extends StatefulWidget {
  const _ScanStartGate({required this.child});

  final Widget child;

  @override
  State<_ScanStartGate> createState() => _ScanStartGateState();
}

class _ScanStartGateState extends State<_ScanStartGate> {
  /// Frames stop arriving when the window is occluded or the platform pauses
  /// vsync, so the scan cannot depend on the transition reporting completion.
  static const Duration _fallbackDelay = Duration(seconds: 1);

  Animation<double>? _animation;
  Timer? _fallback;
  bool _started = false;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fallback ??= Timer(_fallbackDelay, _start);
    _scheduleCheck();
  }

  void _scheduleCheck() {
    if (_started || _checkScheduled) return;
    _checkScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _check();
    });
    // The route may still be offstage with no animation frame pending.
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _check() {
    if (_started || !mounted) return;
    final route = ModalRoute.of(context);
    final animation = route?.animation;
    // The first frame of a push builds the route offstage with the animation
    // pinned at 1.0 (hero measurement); that is not the transition finishing.
    if (route != null && route.offstage) {
      _scheduleCheck();
      return;
    }
    if (animation == null || animation.status == AnimationStatus.completed) {
      _start();
      return;
    }
    if (animation != _animation) {
      _animation?.removeStatusListener(_handleStatus);
      _animation = animation..addStatusListener(_handleStatus);
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _start();
  }

  void _start() {
    if (_started) return;
    _started = true;
    _fallback?.cancel();
    _fallback = null;
    _animation?.removeStatusListener(_handleStatus);
    _animation = null;
    if (!mounted) return;
    context.read<HostScanBloc>().add(const HostScanEvent.initialized());
  }

  @override
  void dispose() {
    _fallback?.cancel();
    _animation?.removeStatusListener(_handleStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
