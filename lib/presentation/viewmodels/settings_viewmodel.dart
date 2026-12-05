import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/repositories/context_repositories.dart';
import '../providers/di_providers.dart';

final settingsViewModelProvider =
    StateNotifierProvider<SettingsViewModel, AppSettings>((ref) {
  return SettingsViewModel(ref.watch(settingsRepositoryProvider));
});

/// MVVM ViewModel managing persistent application settings & manual overrides.
class SettingsViewModel extends StateNotifier<AppSettings> {
  SettingsViewModel(this._repository) : super(const AppSettings()) {
    load();
  }

  final SettingsRepository _repository;

  Future<void> load() async {
    state = await _repository.loadSettings();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _repository.saveSettings(state);
  }

  Future<void> setEngineType(ClassificationEngineType engine) async {
    state = state.copyWith(engineType: engine);
    await _repository.saveSettings(state);
  }

  Future<void> setSimulationMode(bool enabled) async {
    state = state.copyWith(simulationMode: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setSimulationPreset(SimulationPreset preset) async {
    state = state.copyWith(simulationPreset: preset);
    await _repository.saveSettings(state);
  }

  Future<void> setFirebaseSync(bool enabled) async {
    state = state.copyWith(firebaseSyncEnabled: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setAutoApplyPolicies(bool enabled) async {
    state = state.copyWith(autoApplyPolicies: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setSamplingInterval(int intervalMs) async {
    state = state.copyWith(samplingIntervalMs: intervalMs);
    await _repository.saveSettings(state);
  }

  Future<void> setAiPredictionEnabled(bool enabled) async {
    state = state.copyWith(aiPredictionEnabled: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setAutoPreloadPredictedPolicy(bool enabled) async {
    state = state.copyWith(autoPreloadPredictedPolicy: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setAutoApplyPredictedPolicy(bool enabled) async {
    state = state.copyWith(autoApplyPredictedPolicy: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setPredictionConfidenceThreshold(double threshold) async {
    state = state.copyWith(predictionConfidenceThreshold: threshold);
    await _repository.saveSettings(state);
  }

  Future<void> setCampusLocationEnabled(bool enabled) async {
    state = state.copyWith(campusLocationEnabled: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> setSimulateAtCampus(bool enabled) async {
    state = state.copyWith(simulateAtCampus: enabled);
    await _repository.saveSettings(state);
  }

  Future<void> updateCampusLocation({
    required String name,
    required double latitude,
    required double longitude,
    required double radiusMeters,
  }) async {
    state = state.copyWith(
      campusName: name,
      campusLatitude: latitude,
      campusLongitude: longitude,
      campusRadiusMeters: radiusMeters,
    );
    await _repository.saveSettings(state);
  }

  Future<void> setManualOverride({
    required bool enabled,
    CompositeContextMode? mode,
  }) async {
    state = state.copyWith(
      manualOverrideEnabled: enabled,
      manualOverrideMode: enabled
          ? (mode ?? state.manualOverrideMode ?? CompositeContextMode.meeting)
          : null,
      clearManualOverrideMode: !enabled,
    );
  }
}
