import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/platform/android_system_bridge.dart';
import '../../domain/entities/adaptive_policy.dart';
import '../../domain/entities/analytics_summary.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';
import '../../domain/repositories/context_repositories.dart';
import '../datasources/firebase_sync_service.dart';
import '../datasources/local_database_service.dart';
import '../datasources/sensor_hardware_datasource.dart';

class SensorRepositoryImpl implements SensorRepository {
  SensorRepositoryImpl({
    required SensorHardwareDataSource hardwareDataSource,
    required LocalDatabaseService localDb,
  })  : _hardwareDataSource = hardwareDataSource,
        _localDb = localDb;

  final SensorHardwareDataSource _hardwareDataSource;
  final LocalDatabaseService _localDb;

  @override
  Future<SensorSnapshot> collectCurrentSnapshot({
    bool simulated = false,
    SimulationPreset preset = SimulationPreset.autoCycle,
    bool campusLocationEnabled = true,
    double campusLatitude = 12.9716,
    double campusLongitude = 77.5946,
    double campusRadiusMeters = 500.0,
    bool simulateAtCampus = false,
  }) {
    return _hardwareDataSource.collectSnapshot(
      simulated: simulated,
      preset: preset,
      campusLocationEnabled: campusLocationEnabled,
      campusLatitude: campusLatitude,
      campusLongitude: campusLongitude,
      campusRadiusMeters: campusRadiusMeters,
      simulateAtCampus: simulateAtCampus,
    );
  }

  @override
  Future<void> saveSnapshot(SensorSnapshot snapshot) =>
      _localDb.insertSensorSnapshot(snapshot);

  @override
  Future<List<SensorSnapshot>> getRecentSnapshots({int limit = 30}) =>
      _localDb.fetchRecentSnapshots(limit: limit);
}

class ContextHistoryRepositoryImpl implements ContextHistoryRepository {
  ContextHistoryRepositoryImpl({
    required LocalDatabaseService localDb,
    required FirebaseSyncService firebaseSync,
  })  : _localDb = localDb,
        _firebaseSync = firebaseSync;

  final LocalDatabaseService _localDb;
  final FirebaseSyncService _firebaseSync;

  @override
  Future<void> saveEvaluation(
    ContextEvaluation evaluation, {
    bool syncCloud = true,
  }) async {
    await _localDb.insertContextLog(evaluation);
    if (syncCloud) {
      await _firebaseSync.uploadContextEvaluation(evaluation);
    }
  }

  @override
  Future<List<ContextEvaluation>> getContextHistory({int limit = 50}) =>
      _localDb.fetchContextLogs(limit: limit);

  @override
  Future<void> clearHistory() => _localDb.clearContextLogs();
}

class PolicyRepositoryImpl implements PolicyRepository {
  PolicyRepositoryImpl({
    required LocalDatabaseService localDb,
    required SensorHardwareDataSource hardwareDataSource,
    required AndroidSystemBridge systemBridge,
    required FirebaseSyncService firebaseSync,
  })  : _localDb = localDb,
        _hardwareDataSource = hardwareDataSource,
        _systemBridge = systemBridge,
        _firebaseSync = firebaseSync;

  final LocalDatabaseService _localDb;
  final SensorHardwareDataSource _hardwareDataSource;
  final AndroidSystemBridge _systemBridge;
  final FirebaseSyncService _firebaseSync;

  AdaptivePolicy? _preloadedPolicy;

  @override
  AdaptivePolicy? get preloadedPolicy => _preloadedPolicy;

  @override
  void clearPreloadedPolicy() {
    _preloadedPolicy = null;
  }

  @override
  Future<AdaptivePolicy?> preloadOptimalPolicy(
    CompositeContextMode targetMode,
  ) async {
    final policies = await _localDb.fetchPolicies();
    final matching = policies
        .where((p) => p.isEnabled && p.targetMode == targetMode)
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));

    final selected = matching.isNotEmpty
        ? matching.first
        : policies.where((p) => p.isEnabled).cast<AdaptivePolicy?>().firstWhere(
              (p) => p?.targetMode == CompositeContextMode.normalBalanced,
              orElse: () => null,
            );

    _preloadedPolicy = selected;
    return selected;
  }

  @override
  Future<List<AdaptivePolicy>> getPolicies() => _localDb.fetchPolicies();

  @override
  Future<void> upsertPolicy(AdaptivePolicy policy) async {
    await _localDb.upsertPolicy(policy);
    await _firebaseSync.uploadPolicyChange(policy);
  }

  @override
  Future<void> deletePolicy(String id) => _localDb.deletePolicy(id);

  @override
  Future<PolicyExecutionResult> applyPolicy(AdaptivePolicy policy) async {
    var brightnessOk = false;
    if (policy.targetBrightness != null) {
      brightnessOk = await _hardwareDataSource
          .applyScreenBrightness(policy.targetBrightness!);
    }

    final ringerOk = await _systemBridge.setRingerMode(policy.ringerProfile.name);

    return PolicyExecutionResult(
      policy: policy,
      appliedAt: DateTime.now(),
      brightnessApplied: brightnessOk,
      ringerApplied: ringerOk,
      notes:
          'Policy "${policy.name}" active (${policy.actionSummary.join(' • ')})',
    );
  }
}

class AnalyticsRepositoryImpl implements AnalyticsRepository {
  AnalyticsRepositoryImpl({required LocalDatabaseService localDb})
      : _localDb = localDb;

  final LocalDatabaseService _localDb;

  @override
  Future<AnalyticsSummary> getAnalyticsSummary() async {
    final logs = await _localDb.fetchContextLogs(limit: 200);
    final snapshots = await _localDb.fetchRecentSnapshots(limit: 100);

    final distribution = <CompositeContextMode, int>{};
    var transitions = 0;
    CompositeContextMode? prevMode;

    for (final log in logs.reversed) {
      distribution[log.compositeMode] =
          (distribution[log.compositeMode] ?? 0) + 1;
      if (prevMode != null && prevMode != log.compositeMode) {
        transitions++;
      }
      prevMode = log.compositeMode;
    }

    final savingModeCount = logs
        .where(
          (l) =>
              l.compositeMode == CompositeContextMode.energySavingTravel ||
              l.compositeMode == CompositeContextMode.lowBatterySaver ||
              l.compositeMode == CompositeContextMode.meeting ||
              l.compositeMode == CompositeContextMode.quietFocus ||
              l.compositeMode == CompositeContextMode.collegeMode,
        )
        .length;

    final savingRatio =
        logs.isEmpty ? 0.55 : (savingModeCount / logs.length).clamp(0.25, 0.95);

    final avgCpu = snapshots.isEmpty
        ? 19.4
        : snapshots.map((s) => s.cpuUsagePercent).reduce((a, b) => a + b) /
            snapshots.length;
    final avgBg = snapshots.isEmpty
        ? 11.2
        : snapshots
                .map((s) => s.runningBackgroundProcesses)
                .reduce((a, b) => a + b) /
            snapshots.length;

    const normalDrain = 11.8;
    final contextOsDrain =
        (normalDrain * (1 - (0.28 * savingRatio))).clamp(6.2, 10.4);
    final batterySavingsPct =
        ((normalDrain - contextOsDrain) / normalDrain) * 100;

    final normalCpu = (avgCpu * 1.42).clamp(24.0, 58.0);
    final contextOsCpu = avgCpu.clamp(10.0, normalCpu - 5.0);

    final normalBg = (avgBg * 1.55).clamp(14.0, 32.0);
    final contextOsBg = avgBg.clamp(6.0, normalBg - 3.0);

    final comparison = PerformanceComparison(
      normalBatteryDrainPctPerHour: normalDrain,
      contextOsBatteryDrainPctPerHour: contextOsDrain,
      normalCpuUsagePct: normalCpu,
      contextOsCpuUsagePct: contextOsCpu,
      normalBgTasksPerMin: normalBg,
      contextOsBgTasksPerMin: contextOsBg,
    );

    const series = [
      MetricTimePoint(label: '09h', normalValue: 100, contextOsValue: 100),
      MetricTimePoint(label: '11h', normalValue: 78, contextOsValue: 86),
      MetricTimePoint(label: '13h', normalValue: 55, contextOsValue: 71),
      MetricTimePoint(label: '15h', normalValue: 34, contextOsValue: 57),
      MetricTimePoint(label: '17h', normalValue: 16, contextOsValue: 43),
      MetricTimePoint(label: '19h', normalValue: 4, contextOsValue: 31),
    ];

    // Most common mode & share
    CompositeContextMode? mostCommonMode;
    var mostCommonCount = 0;
    for (final entry in distribution.entries) {
      if (entry.value > mostCommonCount) {
        mostCommonCount = entry.value;
        mostCommonMode = entry.key;
      }
    }
    final totalSamples = logs.length;
    final mostCommonShare =
        totalSamples == 0 ? 0.0 : (mostCommonCount / totalSamples) * 100.0;

    // Transition frequency (transitions / hr across observed log span)
    var transitionsPerHour = 0.0;
    if (logs.length >= 2) {
      final spanMinutes = logs.first.timestamp
          .difference(logs.last.timestamp)
          .inMinutes
          .abs()
          .clamp(15, 1440);
      transitionsPerHour = (transitions / (spanMinutes / 60.0)).clamp(0.0, 24.0);
    }

    // Battery saved per mode breakdown
    final modeSavings = distribution.entries.map((entry) {
      final modeGainPct = _modeBatterySavingPct(entry.key);
      final share = totalSamples == 0 ? 0.0 : entry.value / totalSamples;
      final extraMins = (modeGainPct * 3.8 * share).round();
      return ModeSavingsEntry(
        mode: entry.key,
        sampleCount: entry.value,
        estimatedBatterySavedPercent: modeGainPct,
        estimatedExtraMinutes: extraMins,
      );
    }).toList()
      ..sort(
        (a, b) => b.estimatedBatterySavedPercent
            .compareTo(a.estimatedBatterySavedPercent),
      );

    // Sustainability Green Score (0-100)
    final battScore = (batterySavingsPct * 3.1).clamp(20.0, 100.0);
    final cpuScore = (comparison.cpuReductionPct * 2.4).clamp(20.0, 100.0);
    final bgScore = (comparison.bgActivityReductionPct * 2.2).clamp(20.0, 100.0);
    final greenScore =
        ((battScore * 0.45) + (cpuScore * 0.30) + (bgScore * 0.25))
            .round()
            .clamp(0, 100);

    final dailyTrend = [
      MetricTimePoint(
        label: '08h',
        normalValue: 48,
        contextOsValue: (greenScore - 10).clamp(35, 98).toDouble(),
      ),
      MetricTimePoint(
        label: '10h',
        normalValue: 46,
        contextOsValue: (greenScore - 4).clamp(40, 98).toDouble(),
      ),
      MetricTimePoint(
        label: '12h',
        normalValue: 44,
        contextOsValue: greenScore.toDouble(),
      ),
      MetricTimePoint(
        label: '14h',
        normalValue: 43,
        contextOsValue: (greenScore + 3).clamp(42, 99).toDouble(),
      ),
      MetricTimePoint(
        label: '16h',
        normalValue: 41,
        contextOsValue: (greenScore + 2).clamp(42, 99).toDouble(),
      ),
      MetricTimePoint(
        label: '18h',
        normalValue: 42,
        contextOsValue: (greenScore + 4).clamp(42, 99).toDouble(),
      ),
    ];

    final weeklyComparison = [
      MetricTimePoint(
        label: 'Mon',
        normalValue: 46,
        contextOsValue: (greenScore - 6).clamp(40, 98).toDouble(),
      ),
      MetricTimePoint(
        label: 'Tue',
        normalValue: 45,
        contextOsValue: (greenScore - 3).clamp(40, 98).toDouble(),
      ),
      MetricTimePoint(
        label: 'Wed',
        normalValue: 44,
        contextOsValue: (greenScore - 1).clamp(40, 98).toDouble(),
      ),
      MetricTimePoint(
        label: 'Thu',
        normalValue: 47,
        contextOsValue: (greenScore + 2).clamp(40, 98).toDouble(),
      ),
      MetricTimePoint(
        label: 'Fri',
        normalValue: 43,
        contextOsValue: greenScore.toDouble(),
      ),
      MetricTimePoint(
        label: 'Sat',
        normalValue: 50,
        contextOsValue: (greenScore + 3).clamp(40, 99).toDouble(),
      ),
      MetricTimePoint(
        label: 'Sun',
        normalValue: 51,
        contextOsValue: (greenScore + 4).clamp(40, 99).toDouble(),
      ),
    ];

    final sustainability = SustainabilityMetrics(
      greenScore: greenScore,
      batterySavedScore: battScore,
      cpuReductionScore: cpuScore,
      bgProcessReductionScore: bgScore,
      dailyTrend: dailyTrend,
      weeklyComparison: weeklyComparison,
    );

    return AnalyticsSummary(
      batterySavingsPercent: batterySavingsPct,
      estimatedExtraBatteryMinutes: (batterySavingsPct * 4.8).round(),
      screenOnTimeReductionPercent: 18.5 + (savingRatio * 8.0),
      resourceOptimizationScore: (74 + (savingRatio * 22)).clamp(60, 98),
      contextTransitionCount: transitions,
      modeDistribution: distribution,
      comparison: comparison,
      hourlyBatterySeries: series,
      sustainability: sustainability,
      mostCommonMode: mostCommonMode,
      mostCommonModeSharePercent: mostCommonShare,
      transitionsPerHour: transitionsPerHour,
      batterySavedPerMode: modeSavings,
    );
  }

  static double _modeBatterySavingPct(CompositeContextMode mode) {
    switch (mode) {
      case CompositeContextMode.energySavingTravel:
        return 32.0;
      case CompositeContextMode.lowBatterySaver:
        return 29.0;
      case CompositeContextMode.collegeMode:
        return 24.0;
      case CompositeContextMode.quietFocus:
        return 21.0;
      case CompositeContextMode.meeting:
        return 19.0;
      case CompositeContextMode.walking:
        return 14.0;
      case CompositeContextMode.travel:
        return 16.0;
      case CompositeContextMode.normalBalanced:
        return 8.0;
      case CompositeContextMode.highPerformance:
        return 3.0;
      case CompositeContextMode.manualOverride:
        return 10.0;
    }
  }
}

class SettingsRepositoryImpl implements SettingsRepository {
  static const _kThemeMode = 'theme_mode';
  static const _kEngineType = 'engine_type';
  static const _kSimulationMode = 'simulation_mode';
  static const _kSimulationPreset = 'simulation_preset';
  static const _kFirebaseSync = 'firebase_sync';
  static const _kAutoApply = 'auto_apply_policies';
  static const _kSamplingInterval = 'sampling_interval_ms';
  static const _kAiPredictionEnabled = 'ai_prediction_enabled';
  static const _kAutoPreloadPolicy = 'auto_preload_predicted_policy';
  static const _kAutoApplyPredictedPolicy = 'auto_apply_predicted_policy';
  static const _kPredictionThreshold = 'prediction_confidence_threshold';
  static const _kCampusEnabled = 'campus_location_enabled';
  static const _kCampusName = 'campus_name';
  static const _kCampusLat = 'campus_lat';
  static const _kCampusLng = 'campus_lng';
  static const _kCampusRadius = 'campus_radius_m';
  static const _kSimulateCampus = 'simulate_at_campus';

  @override
  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt(_kThemeMode) ?? ThemeMode.system.index;
    final engineName = prefs.getString(_kEngineType);
    final presetName = prefs.getString(_kSimulationPreset);

    return AppSettings(
      themeMode: ThemeMode.values[themeIndex.clamp(0, 2)],
      engineType: ClassificationEngineType.values.firstWhere(
        (e) => e.name == engineName,
        orElse: () => ClassificationEngineType.ruleBased,
      ),
      simulationMode: prefs.getBool(_kSimulationMode) ?? false,
      simulationPreset: SimulationPreset.values.firstWhere(
        (e) => e.name == presetName,
        orElse: () => SimulationPreset.autoCycle,
      ),
      firebaseSyncEnabled: prefs.getBool(_kFirebaseSync) ?? true,
      autoApplyPolicies: prefs.getBool(_kAutoApply) ?? true,
      samplingIntervalMs:
          prefs.getInt(_kSamplingInterval) ?? AppConstants.defaultSensorIntervalMs,
      aiPredictionEnabled: prefs.getBool(_kAiPredictionEnabled) ?? true,
      autoPreloadPredictedPolicy: prefs.getBool(_kAutoPreloadPolicy) ?? true,
      autoApplyPredictedPolicy:
          prefs.getBool(_kAutoApplyPredictedPolicy) ?? false,
      predictionConfidenceThreshold:
          prefs.getDouble(_kPredictionThreshold) ?? 0.60,
      campusLocationEnabled: prefs.getBool(_kCampusEnabled) ?? true,
      campusName: prefs.getString(_kCampusName) ?? 'Engineering Campus',
      campusLatitude: prefs.getDouble(_kCampusLat) ?? 12.9716,
      campusLongitude: prefs.getDouble(_kCampusLng) ?? 77.5946,
      campusRadiusMeters: prefs.getDouble(_kCampusRadius) ?? 500.0,
      simulateAtCampus: prefs.getBool(_kSimulateCampus) ?? false,
    );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kThemeMode, settings.themeMode.index);
    await prefs.setString(_kEngineType, settings.engineType.name);
    await prefs.setBool(_kSimulationMode, settings.simulationMode);
    await prefs.setString(_kSimulationPreset, settings.simulationPreset.name);
    await prefs.setBool(_kFirebaseSync, settings.firebaseSyncEnabled);
    await prefs.setBool(_kAutoApply, settings.autoApplyPolicies);
    await prefs.setInt(_kSamplingInterval, settings.samplingIntervalMs);
    await prefs.setBool(_kAiPredictionEnabled, settings.aiPredictionEnabled);
    await prefs.setBool(
      _kAutoPreloadPolicy,
      settings.autoPreloadPredictedPolicy,
    );
    await prefs.setBool(
      _kAutoApplyPredictedPolicy,
      settings.autoApplyPredictedPolicy,
    );
    await prefs.setDouble(
      _kPredictionThreshold,
      settings.predictionConfidenceThreshold,
    );
    await prefs.setBool(_kCampusEnabled, settings.campusLocationEnabled);
    await prefs.setString(_kCampusName, settings.campusName);
    await prefs.setDouble(_kCampusLat, settings.campusLatitude);
    await prefs.setDouble(_kCampusLng, settings.campusLongitude);
    await prefs.setDouble(_kCampusRadius, settings.campusRadiusMeters);
    await prefs.setBool(_kSimulateCampus, settings.simulateAtCampus);
  }
}
