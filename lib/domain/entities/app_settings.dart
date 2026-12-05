import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import 'detected_context.dart';

/// Preset simulation scenarios so evaluators can test ContextOS modes on emulators.
enum SimulationPreset {
  autoCycle('Dynamic Auto Cycle'),
  energySavingTravel('Walking + Noisy + Battery < 15%'),
  meeting('Stationary + Quiet (Meeting)'),
  travel('Walking + Mobile Data + GPS'),
  collegeCampus('College Campus (Weekday AM)'),
  emergencyBattery('Emergency Battery (< 10%)'),
  chargingHighPerf('Charging + WiFi (High Perf)'),
  runningWorkout('Running + Noisy Outdoor');

  const SimulationPreset(this.label);
  final String label;
}

/// Persistent user configuration for ContextOS.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.engineType = ClassificationEngineType.ruleBased,
    this.simulationMode = false,
    this.simulationPreset = SimulationPreset.autoCycle,
    this.firebaseSyncEnabled = true,
    this.autoApplyPolicies = true,
    this.samplingIntervalMs = AppConstants.defaultSensorIntervalMs,
    this.manualOverrideEnabled = false,
    this.manualOverrideMode,
    this.aiPredictionEnabled = true,
    this.autoPreloadPredictedPolicy = true,
    this.autoApplyPredictedPolicy = false,
    this.predictionConfidenceThreshold = 0.60,
    this.campusLocationEnabled = true,
    this.campusName = 'Engineering Campus',
    this.campusLatitude = 12.9716,
    this.campusLongitude = 77.5946,
    this.campusRadiusMeters = 500.0,
    this.simulateAtCampus = false,
  });

  final ThemeMode themeMode;
  final ClassificationEngineType engineType;
  final bool simulationMode;
  final SimulationPreset simulationPreset;
  final bool firebaseSyncEnabled;
  final bool autoApplyPolicies;
  final int samplingIntervalMs;
  final bool manualOverrideEnabled;
  final CompositeContextMode? manualOverrideMode;
  final bool aiPredictionEnabled;
  final bool autoPreloadPredictedPolicy;
  final bool autoApplyPredictedPolicy;
  final double predictionConfidenceThreshold;
  final bool campusLocationEnabled;
  final String campusName;
  final double campusLatitude;
  final double campusLongitude;
  final double campusRadiusMeters;
  final bool simulateAtCampus;

  AppSettings copyWith({
    ThemeMode? themeMode,
    ClassificationEngineType? engineType,
    bool? simulationMode,
    SimulationPreset? simulationPreset,
    bool? firebaseSyncEnabled,
    bool? autoApplyPolicies,
    int? samplingIntervalMs,
    bool? manualOverrideEnabled,
    CompositeContextMode? manualOverrideMode,
    bool clearManualOverrideMode = false,
    bool? aiPredictionEnabled,
    bool? autoPreloadPredictedPolicy,
    bool? autoApplyPredictedPolicy,
    double? predictionConfidenceThreshold,
    bool? campusLocationEnabled,
    String? campusName,
    double? campusLatitude,
    double? campusLongitude,
    double? campusRadiusMeters,
    bool? simulateAtCampus,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      engineType: engineType ?? this.engineType,
      simulationMode: simulationMode ?? this.simulationMode,
      simulationPreset: simulationPreset ?? this.simulationPreset,
      firebaseSyncEnabled: firebaseSyncEnabled ?? this.firebaseSyncEnabled,
      autoApplyPolicies: autoApplyPolicies ?? this.autoApplyPolicies,
      samplingIntervalMs: samplingIntervalMs ?? this.samplingIntervalMs,
      manualOverrideEnabled:
          manualOverrideEnabled ?? this.manualOverrideEnabled,
      manualOverrideMode: clearManualOverrideMode
          ? null
          : (manualOverrideMode ?? this.manualOverrideMode),
      aiPredictionEnabled: aiPredictionEnabled ?? this.aiPredictionEnabled,
      autoPreloadPredictedPolicy:
          autoPreloadPredictedPolicy ?? this.autoPreloadPredictedPolicy,
      autoApplyPredictedPolicy:
          autoApplyPredictedPolicy ?? this.autoApplyPredictedPolicy,
      predictionConfidenceThreshold:
          predictionConfidenceThreshold ?? this.predictionConfidenceThreshold,
      campusLocationEnabled:
          campusLocationEnabled ?? this.campusLocationEnabled,
      campusName: campusName ?? this.campusName,
      campusLatitude: campusLatitude ?? this.campusLatitude,
      campusLongitude: campusLongitude ?? this.campusLongitude,
      campusRadiusMeters: campusRadiusMeters ?? this.campusRadiusMeters,
      simulateAtCampus: simulateAtCampus ?? this.simulateAtCampus,
    );
  }
}
