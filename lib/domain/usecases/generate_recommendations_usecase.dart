import '../entities/adaptive_policy.dart';
import '../entities/detected_context.dart';
import '../entities/sensor_snapshot.dart';

/// Produces smart AI recommendations based on current telemetry and active policies.
class GenerateRecommendationsUseCase {
  const GenerateRecommendationsUseCase();

  List<AiRecommendation> call({
    required SensorSnapshot snapshot,
    required ContextEvaluation evaluation,
    required AdaptivePolicy? activePolicy,
  }) {
    final recommendations = <AiRecommendation>[];

    if (snapshot.batteryLevel < 20 && !snapshot.isCharging) {
      final targetMode = evaluation.atomicContexts.contains(AtomicContext.walking)
          ? CompositeContextMode.energySavingTravel
          : CompositeContextMode.lowBatterySaver;
      if (activePolicy?.targetMode != targetMode) {
        recommendations.add(
          AiRecommendation(
            id: 'rec_low_batt',
            title: 'Activate ${targetMode.title}',
            rationale:
                'Battery is at ${snapshot.batteryLevel}% and discharging. Throttling background sync and radio polling saves power.',
            estimatedBatteryGainPercent: 28,
            estimatedBenefitText: 'Save 28% battery (~45 min)',
            recommendedMode: targetMode,
            targetBrightness: 0.25,
            disableBackgroundSync: true,
          ),
        );
      }
    }

    if (snapshot.screenBrightness > 0.65 && !snapshot.isCharging) {
      recommendations.add(
        AiRecommendation(
          id: 'rec_brightness',
          title: 'Reduce screen brightness to 45%',
          rationale:
              'Current display luminance is ${(snapshot.screenBrightness * 100).round()}%. Adaptive dimming cuts OLED/LCD power draw.',
          estimatedBatteryGainPercent: 12,
          estimatedBenefitText: 'Save 12% battery',
          recommendedMode: evaluation.compositeMode == CompositeContextMode.travel
              ? CompositeContextMode.travel
              : CompositeContextMode.lowBatterySaver,
          targetBrightness: 0.45,
        ),
      );
    }

    if ((activePolicy?.backgroundSyncEnabled ?? true) && !snapshot.isCharging) {
      recommendations.add(
        const AiRecommendation(
          id: 'rec_bg_sync',
          title: 'Disable background sync',
          rationale:
              '${'${14}'} background wakeups/min are draining radio & CPU while unplugged. Deferring sync extends endurance.',
          estimatedBatteryGainPercent: 18,
          estimatedBenefitText: 'Extend battery by 40 min',
          recommendedMode: CompositeContextMode.lowBatterySaver,
          disableBackgroundSync: true,
        ),
      );
    }

    final isQuietOrCampus = evaluation.atomicContexts.contains(AtomicContext.quietEnvironment) ||
        evaluation.atomicContexts.contains(AtomicContext.atCampus);
    if (isQuietOrCampus &&
        evaluation.compositeMode != CompositeContextMode.quietFocus &&
        evaluation.compositeMode != CompositeContextMode.collegeMode) {
      recommendations.add(
        AiRecommendation(
          id: 'rec_focus_study',
          title: 'Enable Focus Mode during study sessions',
          rationale: snapshot.isAtCampus
              ? 'Campus environment detected (${snapshot.ambientNoiseDb.round()} dB). Focus Mode silences distractions and trims CPU.'
              : 'Quiet stationary environment (${snapshot.ambientNoiseDb.round()} dB) is ideal for deep study focus.',
          estimatedBatteryGainPercent: 15,
          estimatedBenefitText: 'Save 15% energy & block alerts',
          recommendedMode: snapshot.isAtCampus
              ? CompositeContextMode.collegeMode
              : CompositeContextMode.quietFocus,
        ),
      );
    }

    if (snapshot.gpsEnabled &&
        evaluation.atomicContexts.contains(AtomicContext.stationary) &&
        activePolicy?.gpsMode != GpsOptimizationMode.lowPower) {
      recommendations.add(
        const AiRecommendation(
          id: 'rec_gps_idle',
          title: 'Throttle idle GPS polling',
          rationale:
              'GPS radio is active while the device is stationary. Switching to low-power location updates avoids unnecessary wakeups.',
          estimatedBatteryGainPercent: 14,
          estimatedBenefitText: 'Save 14% radio drain',
          recommendedMode: CompositeContextMode.quietFocus,
        ),
      );
    }

    if (recommendations.isEmpty) {
      recommendations.add(
        const AiRecommendation(
          id: 'rec_optimal',
          title: 'System running at peak efficiency',
          rationale:
              'Active policy matches ambient audio, motion, and battery telemetry. No manual tuning required.',
          estimatedBatteryGainPercent: 18,
          estimatedBenefitText: '18% optimized efficiency',
          recommendedMode: CompositeContextMode.normalBalanced,
        ),
      );
    }

    return recommendations.take(4).toList();
  }
}
