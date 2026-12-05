import '../entities/adaptive_policy.dart';
import '../entities/analytics_summary.dart';
import '../entities/app_settings.dart';
import '../entities/detected_context.dart';
import '../entities/sensor_snapshot.dart';

/// Repository contract for live and persisted multi-sensor telemetry.
abstract class SensorRepository {
  Future<SensorSnapshot> collectCurrentSnapshot({
    bool simulated = false,
    SimulationPreset preset = SimulationPreset.autoCycle,
    bool campusLocationEnabled = true,
    double campusLatitude = 12.9716,
    double campusLongitude = 77.5946,
    double campusRadiusMeters = 500.0,
    bool simulateAtCampus = false,
  });

  Future<void> saveSnapshot(SensorSnapshot snapshot);

  Future<List<SensorSnapshot>> getRecentSnapshots({int limit = 30});
}

/// Repository contract for context evaluations and history logs.
abstract class ContextHistoryRepository {
  Future<void> saveEvaluation(ContextEvaluation evaluation, {bool syncCloud = true});

  Future<List<ContextEvaluation>> getContextHistory({int limit = 50});

  Future<void> clearHistory();
}

/// Repository contract for adaptive policies.
abstract class PolicyRepository {
  Future<List<AdaptivePolicy>> getPolicies();

  Future<void> upsertPolicy(AdaptivePolicy policy);

  Future<void> deletePolicy(String id);

  Future<PolicyExecutionResult> applyPolicy(AdaptivePolicy policy);

  /// Stages the optimal policy for a predicted future context in warm standby.
  Future<AdaptivePolicy?> preloadOptimalPolicy(CompositeContextMode targetMode);

  /// Returns the currently preloaded standby policy, if any.
  AdaptivePolicy? get preloadedPolicy;

  /// Clears any staged standby policy.
  void clearPreloadedPolicy();
}

/// Repository contract for computed analytics & Normal vs ContextOS benchmarks.
abstract class AnalyticsRepository {
  Future<AnalyticsSummary> getAnalyticsSummary();
}

/// Repository contract for persistent application settings.
abstract class SettingsRepository {
  Future<AppSettings> loadSettings();

  Future<void> saveSettings(AppSettings settings);
}
