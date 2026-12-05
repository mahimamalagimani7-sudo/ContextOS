import '../entities/detected_context.dart';
import '../entities/sensor_snapshot.dart';

/// Strategy contract allowing seamless switching between Rule-Based and ML classification.
abstract class ContextClassifierEngine {
  ClassificationEngineType get engineType;

  List<ContextRule> get rules;

  ContextEvaluation classify(SensorSnapshot snapshot);
}

/// Evaluates raw sensor telemetry into atomic & composite contexts.
class EvaluateContextUseCase {
  const EvaluateContextUseCase({
    required ContextClassifierEngine ruleEngine,
    required ContextClassifierEngine mlEngine,
  })  : _ruleEngine = ruleEngine,
        _mlEngine = mlEngine;

  final ContextClassifierEngine _ruleEngine;
  final ContextClassifierEngine _mlEngine;

  List<ContextRule> get activeRules => _ruleEngine.rules;

  ContextEvaluation call(
    SensorSnapshot snapshot, {
    required ClassificationEngineType engineType,
    CompositeContextMode? manualOverrideMode,
  }) {
    final evaluation = engineType == ClassificationEngineType.mlLite
        ? _mlEngine.classify(snapshot)
        : _ruleEngine.classify(snapshot);

    if (manualOverrideMode != null) {
      return ContextEvaluation(
        id: evaluation.id,
        timestamp: evaluation.timestamp,
        compositeMode: manualOverrideMode,
        atomicContexts: evaluation.atomicContexts,
        confidence: 1.0,
        engineType: engineType,
        explanation:
            'Manual Override active (${manualOverrideMode.title}). Underlying sensor detection: ${evaluation.compositeMode.title}.',
        matchedRuleNames: ['Manual Override', ...evaluation.matchedRuleNames],
        batteryLevel: evaluation.batteryLevel,
      );
    }

    return evaluation;
  }
}
