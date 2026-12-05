import 'detected_context.dart';

/// Emergency Battery Guardian plan generated when battery drops below 10%.
class EmergencyBatteryPlan {
  const EmergencyBatteryPlan({
    required this.currentBatteryPercent,
    required this.estimatedRemainingMinutes,
    required this.optimizedRemainingMinutes,
    required this.expectedGainMinutes,
    required this.expectedGainPercent,
    required this.recommendedActions,
    required this.targetMode,
    required this.isCritical,
  });

  final int currentBatteryPercent;
  final int estimatedRemainingMinutes;
  final int optimizedRemainingMinutes;
  final int expectedGainMinutes;
  final double expectedGainPercent;
  final List<String> recommendedActions;
  final CompositeContextMode targetMode;
  final bool isCritical;
}
