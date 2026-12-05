import 'detected_context.dart';

/// Time-series point used for real-time and analytics charts.
class MetricTimePoint {
  const MetricTimePoint({
    required this.label,
    required this.normalValue,
    required this.contextOsValue,
  });

  final String label;
  final double normalValue;
  final double contextOsValue;
}

/// Battery saved breakdown attributed to a specific context mode.
class ModeSavingsEntry {
  const ModeSavingsEntry({
    required this.mode,
    required this.sampleCount,
    required this.estimatedBatterySavedPercent,
    required this.estimatedExtraMinutes,
  });

  final CompositeContextMode mode;
  final int sampleCount;
  final double estimatedBatterySavedPercent;
  final int estimatedExtraMinutes;
}

/// Daily Sustainability & Green Efficiency Score (0-100) with trend & weekly charts.
class SustainabilityMetrics {
  const SustainabilityMetrics({
    required this.greenScore,
    required this.batterySavedScore,
    required this.cpuReductionScore,
    required this.bgProcessReductionScore,
    required this.dailyTrend,
    required this.weeklyComparison,
  });

  /// Overall Green Score from 0 to 100.
  final int greenScore;

  /// Component contributions (0-100 scale).
  final double batterySavedScore;
  final double cpuReductionScore;
  final double bgProcessReductionScore;

  /// Hourly efficiency / Green Score progression across the day.
  final List<MetricTimePoint> dailyTrend;

  /// 7-day weekly comparison (Mon-Sun) of Normal vs ContextOS efficiency.
  final List<MetricTimePoint> weeklyComparison;

  String get ratingLabel {
    if (greenScore >= 85) return 'Eco Champion';
    if (greenScore >= 70) return 'High Efficiency';
    if (greenScore >= 50) return 'Balanced';
    return 'Needs Tuning';
  }
}

/// Side-by-side benchmark comparing Normal Mode vs ContextOS Mode.
class PerformanceComparison {
  const PerformanceComparison({
    required this.normalBatteryDrainPctPerHour,
    required this.contextOsBatteryDrainPctPerHour,
    required this.normalCpuUsagePct,
    required this.contextOsCpuUsagePct,
    required this.normalBgTasksPerMin,
    required this.contextOsBgTasksPerMin,
  });

  final double normalBatteryDrainPctPerHour;
  final double contextOsBatteryDrainPctPerHour;
  final double normalCpuUsagePct;
  final double contextOsCpuUsagePct;
  final double normalBgTasksPerMin;
  final double contextOsBgTasksPerMin;

  double get batteryDrainReductionPct => normalBatteryDrainPctPerHour <= 0
      ? 0
      : ((normalBatteryDrainPctPerHour - contextOsBatteryDrainPctPerHour) /
              normalBatteryDrainPctPerHour) *
          100;

  double get cpuReductionPct => normalCpuUsagePct <= 0
      ? 0
      : ((normalCpuUsagePct - contextOsCpuUsagePct) / normalCpuUsagePct) * 100;

  double get bgActivityReductionPct => normalBgTasksPerMin <= 0
      ? 0
      : ((normalBgTasksPerMin - contextOsBgTasksPerMin) /
              normalBgTasksPerMin) *
          100;
}

/// Aggregated analytics metrics displayed in the Analytics & Executive Dashboard.
class AnalyticsSummary {
  const AnalyticsSummary({
    required this.batterySavingsPercent,
    required this.estimatedExtraBatteryMinutes,
    required this.screenOnTimeReductionPercent,
    required this.resourceOptimizationScore,
    required this.contextTransitionCount,
    required this.modeDistribution,
    required this.comparison,
    required this.hourlyBatterySeries,
    required this.sustainability,
    this.mostCommonMode,
    this.mostCommonModeSharePercent = 0,
    this.transitionsPerHour = 0,
    this.batterySavedPerMode = const [],
  });

  final double batterySavingsPercent;
  final int estimatedExtraBatteryMinutes;
  final double screenOnTimeReductionPercent;
  final double resourceOptimizationScore;
  final int contextTransitionCount;
  final Map<CompositeContextMode, int> modeDistribution;
  final PerformanceComparison comparison;
  final List<MetricTimePoint> hourlyBatterySeries;
  final SustainabilityMetrics sustainability;
  final CompositeContextMode? mostCommonMode;
  final double mostCommonModeSharePercent;
  final double transitionsPerHour;
  final List<ModeSavingsEntry> batterySavedPerMode;
}
