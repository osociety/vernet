import 'package:flutter/material.dart';
import 'package:vernet/helper/utils_helper.dart';
import 'package:vernet/utils/localization.dart';

/// The numbered steps that resolve one finding.
class FindingRemediationSteps extends StatelessWidget {
  const FindingRemediationSteps({super.key, required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.findingHowToFix, style: textTheme.titleSmall),
        const SizedBox(height: 6),
        for (final step in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(step, style: textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// The done toggle and the shortcut to the gateway's admin page.
class FindingRemediationActions extends StatelessWidget {
  const FindingRemediationActions({
    super.key,
    required this.done,
    this.onDoneChanged,
    this.gatewayIp,
  });

  final bool done;
  final ValueChanged<bool>? onDoneChanged;
  final String? gatewayIp;

  @override
  Widget build(BuildContext context) {
    final gateway = gatewayIp;
    if (onDoneChanged == null && (gateway == null || gateway.isEmpty)) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        if (onDoneChanged != null)
          TextButton.icon(
            onPressed: () => onDoneChanged!(!done),
            icon: Icon(
              done ? Icons.undo : Icons.check_circle_outline,
              size: 18,
            ),
            label: Text(done ? l10n.findingMarkOpen : l10n.findingMarkDone),
          ),
        if (gateway != null && gateway.isNotEmpty)
          TextButton.icon(
            onPressed: () => launchURLWithWarning(context, 'http://$gateway'),
            icon: const Icon(Icons.router_outlined, size: 18),
            label: Text(l10n.findingOpenRouter),
          ),
      ],
    );
  }
}
