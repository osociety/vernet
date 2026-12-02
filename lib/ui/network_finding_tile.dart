import 'package:flutter/material.dart';
import 'package:vernet/models/network_finding.dart';
import 'package:vernet/ui/adaptive/adaptive_list.dart';
import 'package:vernet/ui/finding_remediation.dart';
import 'package:vernet/ui/semantic_colors.dart';
import 'package:vernet/utils/localization.dart';

/// One security finding, colored by severity.
///
/// Tapping the row unfolds the steps that fix it, plus the done toggle and the
/// shortcut to the gateway's admin page. The row stays compact because a
/// device can have several findings at once.
class NetworkFindingTile extends StatefulWidget {
  const NetworkFindingTile({
    super.key,
    required this.finding,
    this.done = false,
    this.onDoneChanged,
    this.gatewayIp,
  });

  final NetworkFinding finding;

  /// Whether the user marked this recommendation done for the current scan.
  final bool done;

  /// Null when no repository is available, which hides the toggle.
  final ValueChanged<bool>? onDoneChanged;

  final String? gatewayIp;

  @override
  State<NetworkFindingTile> createState() => _NetworkFindingTileState();
}

class _NetworkFindingTileState extends State<NetworkFindingTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final finding = widget.finding;
    final colors = Theme.of(context).colorScheme;
    final color = switch (finding.severity) {
      NetworkFindingSeverity.critical => colors.critical,
      NetworkFindingSeverity.warning => colors.warning,
      NetworkFindingSeverity.info => colors.info,
    };
    final icon = switch (finding.severity) {
      NetworkFindingSeverity.critical => Icons.error_outline,
      NetworkFindingSeverity.warning => Icons.warning_amber_rounded,
      NetworkFindingSeverity.info => Icons.info_outline,
    };
    final label = switch (finding.severity) {
      NetworkFindingSeverity.critical => context.l10n.securitySeverityCritical,
      NetworkFindingSeverity.warning => context.l10n.securitySeverityWarning,
      NetworkFindingSeverity.info => context.l10n.securitySeverityInfo,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdaptiveListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          minVerticalPadding: 8,
          leading: widget.done
              ? Tooltip(
                  message: context.l10n.findingDoneTooltip,
                  child: Icon(
                    Icons.check_circle,
                    color: colors.success,
                    size: 22,
                  ),
                )
              : Icon(icon, color: color, size: 22),
          title: Text(
            finding.title,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          subtitle: Text(finding.description),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SeverityChip(label: label, color: color),
              const SizedBox(width: 4),
              Icon(
                _expanded ? Icons.expand_less : Icons.expand_more,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FindingRemediationSteps(steps: finding.remediation),
                const SizedBox(height: 8),
                FindingRemediationActions(
                  done: widget.done,
                  onDoneChanged: widget.onDoneChanged,
                  gatewayIp: widget.gatewayIp,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SeverityChip extends StatelessWidget {
  const _SeverityChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
