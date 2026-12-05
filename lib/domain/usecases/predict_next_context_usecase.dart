import '../entities/adaptive_policy.dart';
import '../entities/context_prediction.dart';
import '../entities/detected_context.dart';
import '../entities/sensor_snapshot.dart';
import '../repositories/context_repositories.dart';

/// Contract for an on-device lightweight ML next-context predictor.
abstract class ContextPredictorModel {
  String get modelName;

  /// Trains or updates internal model weights from historical context logs.
  void train(List<ContextEvaluation> history);

  /// Predicts the upcoming context before the transition occurs.
  ContextPrediction predict({
    required DateTime now,
    required ContextEvaluation? currentEvaluation,
    required SensorSnapshot? currentSnapshot,
    required List<ContextEvaluation> history,
    bool isDemoSimulation = false,
  });
}

/// Predicts the next context from behavioral history and preloads the optimal policy
/// before the predicted transition (e.g., Walking Mode at 9:00 AM) begins.
class PredictNextContextUseCase {
  const PredictNextContextUseCase({
    required ContextPredictorModel predictor,
    required PolicyRepository policyRepository,
  })  : _predictor = predictor,
        _policyRepository = policyRepository;

  final ContextPredictorModel _predictor;
  final PolicyRepository _policyRepository;

  Future<ContextPrediction> call({
    required DateTime now,
    required ContextEvaluation? currentEvaluation,
    required SensorSnapshot? currentSnapshot,
    required List<ContextEvaluation> history,
    bool autoPreload = true,
    double confidenceThreshold = 0.60,
    bool isDemoSimulation = false,
  }) async {
    _predictor.train(history);
    final rawPrediction = _predictor.predict(
      now: now,
      currentEvaluation: currentEvaluation,
      currentSnapshot: currentSnapshot,
      history: history,
      isDemoSimulation: isDemoSimulation,
    );

    final shouldPreload = autoPreload &&
        rawPrediction.confidence >= confidenceThreshold &&
        rawPrediction.predictedMode != currentEvaluation?.compositeMode;

    AdaptivePolicy? stagedPolicy;
    var isPreloaded = false;

    if (shouldPreload) {
      stagedPolicy = await _policyRepository
          .preloadOptimalPolicy(rawPrediction.predictedMode);
      isPreloaded = stagedPolicy != null;
    } else {
      // Still resolve the candidate policy for inspection without staging it.
      final policies = await _policyRepository.getPolicies();
      final matches = policies
          .where(
            (p) =>
                p.isEnabled && p.targetMode == rawPrediction.predictedMode,
          )
          .toList()
        ..sort((a, b) => b.priority.compareTo(a.priority));
      stagedPolicy = matches.isNotEmpty ? matches.first : null;
      if (currentEvaluation?.compositeMode != rawPrediction.predictedMode) {
        _policyRepository.clearPreloadedPolicy();
      }
    }

    return rawPrediction.copyWith(
      preloadedPolicy: stagedPolicy,
      isPreloaded: isPreloaded,
    );
  }
}
