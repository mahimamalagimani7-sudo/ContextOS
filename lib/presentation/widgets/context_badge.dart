import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/detected_context.dart';

/// Visual styling helper mapping CompositeContextMode to semantic colors and icons.
class ContextModeVisuals {
  const ContextModeVisuals._();

  static Color colorFor(CompositeContextMode mode, ColorScheme scheme) {
    switch (mode) {
      case CompositeContextMode.energySavingTravel:
        return AppTheme.warning;
      case CompositeContextMode.lowBatterySaver:
        return AppTheme.danger;
      case CompositeContextMode.meeting:
        return scheme.tertiary;
      case CompositeContextMode.travel:
        return AppTheme.info;
      case CompositeContextMode.walking:
        return Colors.teal;
      case CompositeContextMode.collegeMode:
        return Colors.indigo;
      case CompositeContextMode.highPerformance:
        return AppTheme.success;
      case CompositeContextMode.quietFocus:
        return scheme.secondary;
      case CompositeContextMode.normalBalanced:
        return scheme.primary;
      case CompositeContextMode.manualOverride:
        return Colors.deepPurple;
    }
  }

  static IconData iconFor(CompositeContextMode mode) {
    switch (mode) {
      case CompositeContextMode.energySavingTravel:
        return Icons.battery_saver_rounded;
      case CompositeContextMode.lowBatterySaver:
        return Icons.battery_alert_rounded;
      case CompositeContextMode.meeting:
        return Icons.notifications_paused_rounded;
      case CompositeContextMode.travel:
        return Icons.commute_rounded;
      case CompositeContextMode.walking:
        return Icons.directions_walk_rounded;
      case CompositeContextMode.collegeMode:
        return Icons.school_rounded;
      case CompositeContextMode.highPerformance:
        return Icons.bolt_rounded;
      case CompositeContextMode.quietFocus:
        return Icons.self_improvement_rounded;
      case CompositeContextMode.normalBalanced:
        return Icons.tune_rounded;
      case CompositeContextMode.manualOverride:
        return Icons.pan_tool_alt_rounded;
    }
  }
}

/// Compact pill badge representing the detected composite context mode.
class ContextModeBadge extends StatelessWidget {
  const ContextModeBadge({
    super.key,
    required this.mode,
    this.confidence,
  });

  final CompositeContextMode mode;
  final double? confidence;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = ContextModeVisuals.colorFor(mode, scheme);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ContextModeVisuals.iconFor(mode), size: 18, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              mode.title,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          if (confidence != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${(confidence! * 100).round()}%',
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
