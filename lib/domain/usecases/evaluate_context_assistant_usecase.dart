import '../entities/adaptive_policy.dart';
import '../entities/analytics_summary.dart';
import '../entities/context_assistant_insight.dart';
import '../entities/detected_context.dart';
import '../entities/sensor_snapshot.dart';

/// Evaluates current telemetry, context, and active policy to produce
/// a cohesive ContextOS Assistant summary with Optimization Score (0-100).
class EvaluateContextAssistantUseCase {
  const EvaluateContextAssistantUseCase();

  ContextAssistantInsight call({
    required SensorSnapshot snapshot,
    required ContextEvaluation evaluation,
    required AdaptivePolicy? activePolicy,
    AnalyticsSummary? analytics,
  }) {
    final atomic = evaluation.atomicContexts;
    final currentSummary = _buildContextSummary(snapshot, evaluation);
    final score = _computeOptimizationScore(
      snapshot: snapshot,
      evaluation: evaluation,
      activePolicy: activePolicy,
      analytics: analytics,
    );

    final isWalkingOrRunning = atomic.contains(AtomicContext.walking) ||
        atomic.contains(AtomicContext.running);
    final isLowBattery = !snapshot.isCharging && snapshot.batteryLevel < 20;

    // Case 1: Walking + Low Battery -> Switch to Travel Saver Mode (+1 Hour Battery)
    if (isWalkingOrRunning && isLowBattery) {
      final alreadyActive =
          activePolicy?.targetMode == CompositeContextMode.energySavingTravel;
      return ContextAssistantInsight(
        currentContextSummary: currentSummary,
        recommendedAction: alreadyActive
            ? 'Travel Saver Mode Active'
            : 'Switch to Travel Saver Mode',
        expectedBatterySavings: '+1 Hour Battery',
        optimizationScore: score,
        isActionNeeded: !alreadyActive,
        recommendedMode: CompositeContextMode.energySavingTravel,
        targetBrightness: 0.25,
        rationale: alreadyActive
            ? 'Travel Saver Mode is throttling background sync, GPS polling, and brightness while moving.'
            : 'Active motion combined with ${snapshot.batteryLevel}% battery increases drain. Switching to Travel Saver Mode preserves up to 1 extra hour.',
      );
    }

    // Case 2: Critical / Low Battery while stationary
    if (isLowBattery) {
      final alreadyActive =
          activePolicy?.targetMode == CompositeContextMode.lowBatterySaver;
      return ContextAssistantInsight(
        currentContextSummary: currentSummary,
        recommendedAction: alreadyActive
            ? 'Low Battery Saver Active'
            : 'Activate Low Battery Saver Mode',
        expectedBatterySavings: '+50 min Battery',
        optimizationScore: score,
        isActionNeeded: !alreadyActive,
        recommendedMode: CompositeContextMode.lowBatterySaver,
        targetBrightness: 0.25,
        rationale: alreadyActive
            ? 'Background sync and CPU frequency are capped to protect remaining battery.'
            : 'Battery is at ${snapshot.batteryLevel}% and discharging. Dimming display and halting background sync extends runtime.',
      );
    }

    // Case 3: Weekday morning at Campus -> Enable College Mode
    final isWeekdayMorning = snapshot.timestamp.weekday <= 5 &&
        snapshot.timestamp.hour >= 8 &&
        snapshot.timestamp.hour < 13;
    if (atomic.contains(AtomicContext.atCampus) && isWeekdayMorning) {
      final alreadyActive =
          activePolicy?.targetMode == CompositeContextMode.collegeMode;
      return ContextAssistantInsight(
        currentContextSummary: currentSummary,
        recommendedAction: alreadyActive
            ? 'College Focus Mode Active'
            : 'Enable College Mode',
        expectedBatterySavings: '+45 min Battery',
        optimizationScore: score,
        isActionNeeded: !alreadyActive,
        recommendedMode: CompositeContextMode.collegeMode,
        targetBrightness: 0.45,
        rationale: alreadyActive
            ? 'Notifications are silenced, Focus Mode is enabled, and background distractions are restricted.'
            : 'Campus location detected during morning hours. College Mode silences non-essential alerts and saves power.',
      );
    }

    // Case 4: High screen brightness while on battery
    if (!snapshot.isCharging && snapshot.screenBrightness > 0.68) {
      return ContextAssistantInsight(
        currentContextSummary: currentSummary,
        recommendedAction: 'Lower Display Brightness to 45%',
        expectedBatterySavings: '+35 min Battery',
        optimizationScore: score,
        isActionNeeded: true,
        recommendedMode: evaluation.compositeMode == CompositeContextMode.travel
            ? CompositeContextMode.travel
            : CompositeContextMode.quietFocus,
        targetBrightness: 0.45,
        rationale:
            'Screen luminance is ${(snapshot.screenBrightness * 100).round()}% on battery. Adaptive dimming cuts display energy draw.',
      );
    }

    // Case 5: Stationary with GPS active
    if (atomic.contains(AtomicContext.stationary) &&
        snapshot.gpsEnabled &&
        activePolicy?.gpsMode != GpsOptimizationMode.lowPower) {
      return ContextAssistantInsight(
        currentContextSummary: currentSummary,
        recommendedAction: 'Switch to Quiet Focus (Throttle GPS)',
        expectedBatterySavings: '+30 min Battery',
        optimizationScore: score,
        isActionNeeded: true,
        recommendedMode: CompositeContextMode.quietFocus,
        rationale:
            'High-accuracy GPS is active while stationary. Switching to low-power location updates reduces radio drain.',
      );
    }

    // Case 6: Optimal / Balanced
    return ContextAssistantInsight(
      currentContextSummary: currentSummary,
      recommendedAction: 'Optimal Profile Active (${evaluation.compositeMode.title})',
      expectedBatterySavings: '+${analytics?.estimatedExtraBatteryMinutes ?? 40} min Saved',
      optimizationScore: score,
      isActionNeeded: false,
      rationale:
          'Device subsystems, sensor polling, and power governor are aligned with your live context.',
    );
  }

  String _buildContextSummary(
    SensorSnapshot snapshot,
    ContextEvaluation evaluation,
  ) {
    final atomic = evaluation.atomicContexts;
    final parts = <String>[];

    if (atomic.contains(AtomicContext.walking)) {
      parts.add('Walking');
    } else if (atomic.contains(AtomicContext.running)) {
      parts.add('Running');
    } else if (atomic.contains(AtomicContext.stationary)) {
      parts.add('Stationary');
    }

    if (!snapshot.isCharging && snapshot.batteryLevel < 20) {
      parts.add('Low Battery');
    } else if (atomic.contains(AtomicContext.charging)) {
      parts.add('Charging');
    } else if (atomic.contains(AtomicContext.atCampus)) {
      parts.add('At Campus');
    } else if (atomic.contains(AtomicContext.quietEnvironment)) {
      parts.add('Quiet Space');
    } else if (atomic.contains(AtomicContext.noisyEnvironment)) {
      parts.add('Noisy Area');
    }

    if (parts.isEmpty) {
      return evaluation.compositeMode.title;
    }
    return parts.join(' + ');
  }

  int _computeOptimizationScore({
    required SensorSnapshot snapshot,
    required ContextEvaluation evaluation,
    required AdaptivePolicy? activePolicy,
    AnalyticsSummary? analytics,
  }) {
    var score = analytics?.resourceOptimizationScore.round() ?? 82;

    if (activePolicy != null &&
        activePolicy.targetMode == evaluation.compositeMode) {
      score += 8;
    } else if (activePolicy == null) {
      score -= 10;
    }

    if (!snapshot.isCharging && snapshot.screenBrightness > 0.72) {
      score -= 12;
    }
    if (!snapshot.isCharging &&
        snapshot.batteryLevel < 20 &&
        (activePolicy?.backgroundSyncEnabled ?? true)) {
      score -= 14;
    }
    if (snapshot.gpsEnabled &&
        evaluation.atomicContexts.contains(AtomicContext.stationary) &&
        activePolicy?.gpsMode != GpsOptimizationMode.lowPower) {
      score -= 8;
    }
    if (snapshot.cpuUsagePercent > 45) {
      score -= 6;
    }

    return score.clamp(38, 99);
  }
}
