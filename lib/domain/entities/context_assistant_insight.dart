import 'detected_context.dart';

/// Structured copilot telemetry & actionable guidance for the ContextOS Assistant card.
class ContextAssistantInsight {
  const ContextAssistantInsight({
    required this.currentContextSummary,
    required this.recommendedAction,
    required this.expectedBatterySavings,
    required this.optimizationScore,
    required this.isActionNeeded,
    required this.rationale,
    this.recommendedMode,
    this.targetBrightness,
  });

  final String currentContextSummary;
  final String recommendedAction;
  final String expectedBatterySavings;
  final int optimizationScore;
  final bool isActionNeeded;
  final String rationale;
  final CompositeContextMode? recommendedMode;
  final double? targetBrightness;
}
