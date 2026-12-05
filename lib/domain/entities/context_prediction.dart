import 'adaptive_policy.dart';
import 'detected_context.dart';

/// Confidence score entry for a candidate next context mode.
class PredictedModeScore {
  const PredictedModeScore({
    required this.mode,
    required this.confidence,
  });

  final CompositeContextMode mode;

  /// Normalized probability in [0.0, 1.0].
  final double confidence;

  int get confidencePercent => (confidence * 100).round();
}

/// Forecast probability sample at a future minute offset for the visual prediction graph.
class PredictionTimelinePoint {
  const PredictionTimelinePoint({
    required this.offsetMinutes,
    required this.label,
    required this.predictedModeProbability,
    required this.currentModeProbability,
  });

  final int offsetMinutes;
  final String label;
  final double predictedModeProbability;
  final double currentModeProbability;
}

/// Summary of a recurring behavioral routine learned by the ML predictor.
class BehavioralRoutinePattern {
  const BehavioralRoutinePattern({
    required this.mode,
    required this.typicalHour,
    required this.typicalMinute,
    required this.occurrences,
    required this.weekdayOnly,
    required this.confidence,
  });

  final CompositeContextMode mode;
  final int typicalHour;
  final int typicalMinute;
  final int occurrences;
  final bool weekdayOnly;
  final double confidence;

  String get formattedTime {
    final period = typicalHour >= 12 ? 'PM' : 'AM';
    final hour12 = typicalHour % 12 == 0 ? 12 : typicalHour % 12;
    final minStr = typicalMinute.toString().padLeft(2, '0');
    return '$hour12:$minStr $period';
  }
}

/// Output of the on-device AI Next-Context Prediction Module.
class ContextPrediction {
  const ContextPrediction({
    required this.id,
    required this.predictedMode,
    required this.confidence,
    required this.generatedAt,
    required this.targetTime,
    required this.horizonMinutes,
    required this.modelName,
    required this.rationale,
    required this.topCandidates,
    required this.featureSignals,
    required this.trainingSamplesCount,
    this.preloadedPolicy,
    this.isPreloaded = false,
    this.isAutoApplied = false,
    this.isDemoSimulation = false,
    this.learnedRoutines = const [],
    this.timelineSeries = const [],
  });

  final String id;
  final CompositeContextMode predictedMode;

  /// Confidence probability in [0.0, 1.0].
  final double confidence;
  final DateTime generatedAt;
  final DateTime targetTime;
  final int horizonMinutes;
  final String modelName;
  final String rationale;
  final List<PredictedModeScore> topCandidates;
  final List<String> featureSignals;
  final int trainingSamplesCount;
  final AdaptivePolicy? preloadedPolicy;
  final bool isPreloaded;
  final bool isAutoApplied;
  final bool isDemoSimulation;
  final List<BehavioralRoutinePattern> learnedRoutines;
  final List<PredictionTimelinePoint> timelineSeries;

  int get confidencePercent => (confidence * 100).round();

  String get formattedTargetTime {
    final period = targetTime.hour >= 12 ? 'PM' : 'AM';
    final hour12 = targetTime.hour % 12 == 0 ? 12 : targetTime.hour % 12;
    final minStr = targetTime.minute.toString().padLeft(2, '0');
    return '$hour12:$minStr $period';
  }

  ContextPrediction copyWith({
    String? id,
    CompositeContextMode? predictedMode,
    double? confidence,
    DateTime? generatedAt,
    DateTime? targetTime,
    int? horizonMinutes,
    String? modelName,
    String? rationale,
    List<PredictedModeScore>? topCandidates,
    List<String>? featureSignals,
    int? trainingSamplesCount,
    AdaptivePolicy? preloadedPolicy,
    bool? isPreloaded,
    bool? isAutoApplied,
    bool? isDemoSimulation,
    List<BehavioralRoutinePattern>? learnedRoutines,
    List<PredictionTimelinePoint>? timelineSeries,
  }) {
    return ContextPrediction(
      id: id ?? this.id,
      predictedMode: predictedMode ?? this.predictedMode,
      confidence: confidence ?? this.confidence,
      generatedAt: generatedAt ?? this.generatedAt,
      targetTime: targetTime ?? this.targetTime,
      horizonMinutes: horizonMinutes ?? this.horizonMinutes,
      modelName: modelName ?? this.modelName,
      rationale: rationale ?? this.rationale,
      topCandidates: topCandidates ?? this.topCandidates,
      featureSignals: featureSignals ?? this.featureSignals,
      trainingSamplesCount: trainingSamplesCount ?? this.trainingSamplesCount,
      preloadedPolicy: preloadedPolicy ?? this.preloadedPolicy,
      isPreloaded: isPreloaded ?? this.isPreloaded,
      isAutoApplied: isAutoApplied ?? this.isAutoApplied,
      isDemoSimulation: isDemoSimulation ?? this.isDemoSimulation,
      learnedRoutines: learnedRoutines ?? this.learnedRoutines,
      timelineSeries: timelineSeries ?? this.timelineSeries,
    );
  }
}
