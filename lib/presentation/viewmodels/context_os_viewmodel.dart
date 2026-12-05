import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../data/datasources/firebase_sync_service.dart';
import '../../data/datasources/sensor_hardware_datasource.dart';
import '../../data/engines/temporal_context_predictor.dart';
import '../../domain/entities/adaptive_policy.dart';
import '../../domain/entities/analytics_summary.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/context_assistant_insight.dart';
import '../../domain/entities/context_prediction.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/emergency_battery_plan.dart';
import '../../domain/entities/sensor_snapshot.dart';
import '../../domain/entities/voice_command.dart';
import '../../domain/repositories/context_repositories.dart';
import '../../domain/usecases/apply_policy_usecase.dart';
import '../../domain/usecases/evaluate_context_assistant_usecase.dart';
import '../../domain/usecases/evaluate_context_usecase.dart';
import '../../domain/usecases/evaluate_emergency_battery_usecase.dart';
import '../../domain/usecases/generate_recommendations_usecase.dart';
import '../../domain/usecases/predict_next_context_usecase.dart';
import '../providers/di_providers.dart';
import 'settings_viewmodel.dart';

class ContextOsState {
  const ContextOsState({
    required this.initialized,
    required this.isMonitoring,
    required this.currentSnapshot,
    required this.recentSnapshots,
    required this.currentEvaluation,
    required this.contextHistory,
    required this.activePolicyExecution,
    required this.recommendations,
    required this.dismissedRecommendationIds,
    required this.analyticsSummary,
    required this.rules,
    this.currentPrediction,
    this.assistantInsight,
    this.isDemoRoutineActive = false,
    this.emergencyPlan,
    this.lastVoiceFeedback,
    this.recommendationsFocusTick = 0,
    this.isAccelLive = false,
    this.isNoiseLive = false,
    this.isMicGranted = false,
    this.isLocationGranted = false,
    this.isNativeBridgeConnected = false,
  });

  final bool initialized;
  final bool isMonitoring;
  final SensorSnapshot? currentSnapshot;
  final List<SensorSnapshot> recentSnapshots;
  final ContextEvaluation? currentEvaluation;
  final List<ContextEvaluation> contextHistory;
  final PolicyExecutionResult? activePolicyExecution;
  final List<AiRecommendation> recommendations;
  final Set<String> dismissedRecommendationIds;
  final AnalyticsSummary? analyticsSummary;
  final List<ContextRule> rules;
  final ContextPrediction? currentPrediction;
  final ContextAssistantInsight? assistantInsight;
  final bool isDemoRoutineActive;
  final EmergencyBatteryPlan? emergencyPlan;
  final String? lastVoiceFeedback;
  final int recommendationsFocusTick;
  final bool isAccelLive;
  final bool isNoiseLive;
  final bool isMicGranted;
  final bool isLocationGranted;
  final bool isNativeBridgeConnected;

  List<AiRecommendation> get visibleRecommendations => recommendations
      .where((r) => !dismissedRecommendationIds.contains(r.id))
      .toList();

  ContextOsState copyWith({
    bool? initialized,
    bool? isMonitoring,
    SensorSnapshot? currentSnapshot,
    List<SensorSnapshot>? recentSnapshots,
    ContextEvaluation? currentEvaluation,
    List<ContextEvaluation>? contextHistory,
    PolicyExecutionResult? activePolicyExecution,
    List<AiRecommendation>? recommendations,
    Set<String>? dismissedRecommendationIds,
    AnalyticsSummary? analyticsSummary,
    List<ContextRule>? rules,
    ContextPrediction? currentPrediction,
    bool clearPrediction = false,
    ContextAssistantInsight? assistantInsight,
    bool? isDemoRoutineActive,
    EmergencyBatteryPlan? emergencyPlan,
    bool clearEmergencyPlan = false,
    String? lastVoiceFeedback,
    int? recommendationsFocusTick,
    bool? isAccelLive,
    bool? isNoiseLive,
    bool? isMicGranted,
    bool? isLocationGranted,
    bool? isNativeBridgeConnected,
  }) {
    return ContextOsState(
      initialized: initialized ?? this.initialized,
      isMonitoring: isMonitoring ?? this.isMonitoring,
      currentSnapshot: currentSnapshot ?? this.currentSnapshot,
      recentSnapshots: recentSnapshots ?? this.recentSnapshots,
      currentEvaluation: currentEvaluation ?? this.currentEvaluation,
      contextHistory: contextHistory ?? this.contextHistory,
      activePolicyExecution:
          activePolicyExecution ?? this.activePolicyExecution,
      recommendations: recommendations ?? this.recommendations,
      dismissedRecommendationIds:
          dismissedRecommendationIds ?? this.dismissedRecommendationIds,
      analyticsSummary: analyticsSummary ?? this.analyticsSummary,
      rules: rules ?? this.rules,
      currentPrediction: clearPrediction
          ? null
          : (currentPrediction ?? this.currentPrediction),
      assistantInsight: assistantInsight ?? this.assistantInsight,
      isDemoRoutineActive: isDemoRoutineActive ?? this.isDemoRoutineActive,
      emergencyPlan: clearEmergencyPlan
          ? null
          : (emergencyPlan ?? this.emergencyPlan),
      lastVoiceFeedback: lastVoiceFeedback ?? this.lastVoiceFeedback,
      recommendationsFocusTick:
          recommendationsFocusTick ?? this.recommendationsFocusTick,
      isAccelLive: isAccelLive ?? this.isAccelLive,
      isNoiseLive: isNoiseLive ?? this.isNoiseLive,
      isMicGranted: isMicGranted ?? this.isMicGranted,
      isLocationGranted: isLocationGranted ?? this.isLocationGranted,
      isNativeBridgeConnected:
          isNativeBridgeConnected ?? this.isNativeBridgeConnected,
    );
  }

  factory ContextOsState.initial(List<ContextRule> rules) => ContextOsState(
        initialized: false,
        isMonitoring: true,
        currentSnapshot: null,
        recentSnapshots: const [],
        currentEvaluation: null,
        contextHistory: const [],
        activePolicyExecution: null,
        recommendations: const [],
        dismissedRecommendationIds: const {},
        analyticsSummary: null,
        rules: rules,
        currentPrediction: null,
        isDemoRoutineActive: false,
      );
}

final contextOsViewModelProvider =
    StateNotifierProvider<ContextOsViewModel, ContextOsState>((ref) {
  final vm = ContextOsViewModel(
    ref: ref,
    sensorRepository: ref.watch(sensorRepositoryProvider),
    historyRepository: ref.watch(contextHistoryRepositoryProvider),
    policyRepository: ref.watch(policyRepositoryProvider),
    analyticsRepository: ref.watch(analyticsRepositoryProvider),
    evaluateContextUseCase: ref.watch(evaluateContextUseCaseProvider),
    applyPolicyUseCase: ref.watch(applyPolicyUseCaseProvider),
    recommendationsUseCase: ref.watch(generateRecommendationsUseCaseProvider),
    assistantUseCase: ref.watch(evaluateContextAssistantUseCaseProvider),
    emergencyBatteryUseCase: ref.watch(evaluateEmergencyBatteryUseCaseProvider),
    predictNextContextUseCase: ref.watch(predictNextContextUseCaseProvider),
    hardwareDataSource: ref.watch(sensorHardwareDataSourceProvider),
    firebaseSyncService: ref.watch(firebaseSyncServiceProvider),
  );

  ref.listen<AppSettings>(settingsViewModelProvider, (previous, next) {
    vm.onSettingsChanged(previous, next);
  });

  return vm;
});

/// Central MVVM ViewModel orchestrating real-time sensor polling,
/// context classification, dynamic policy execution, AI next-context prediction,
/// and analytics aggregation.
class ContextOsViewModel extends StateNotifier<ContextOsState> {
  ContextOsViewModel({
    required Ref ref,
    required SensorRepository sensorRepository,
    required ContextHistoryRepository historyRepository,
    required PolicyRepository policyRepository,
    required AnalyticsRepository analyticsRepository,
    required EvaluateContextUseCase evaluateContextUseCase,
    required ApplyPolicyUseCase applyPolicyUseCase,
    required GenerateRecommendationsUseCase recommendationsUseCase,
    required EvaluateContextAssistantUseCase assistantUseCase,
    required EvaluateEmergencyBatteryUseCase emergencyBatteryUseCase,
    required PredictNextContextUseCase predictNextContextUseCase,
    required SensorHardwareDataSource hardwareDataSource,
    required FirebaseSyncService firebaseSyncService,
  })  : _ref = ref,
        _sensorRepository = sensorRepository,
        _historyRepository = historyRepository,
        _policyRepository = policyRepository,
        _analyticsRepository = analyticsRepository,
        _evaluateContextUseCase = evaluateContextUseCase,
        _applyPolicyUseCase = applyPolicyUseCase,
        _recommendationsUseCase = recommendationsUseCase,
        _assistantUseCase = assistantUseCase,
        _emergencyBatteryUseCase = emergencyBatteryUseCase,
        _predictNextContextUseCase = predictNextContextUseCase,
        _hardwareDataSource = hardwareDataSource,
        _firebaseSyncService = firebaseSyncService,
        super(ContextOsState.initial(evaluateContextUseCase.activeRules));

  final Ref _ref;
  final SensorRepository _sensorRepository;
  final ContextHistoryRepository _historyRepository;
  final PolicyRepository _policyRepository;
  final AnalyticsRepository _analyticsRepository;
  final EvaluateContextUseCase _evaluateContextUseCase;
  final ApplyPolicyUseCase _applyPolicyUseCase;
  final GenerateRecommendationsUseCase _recommendationsUseCase;
  final EvaluateContextAssistantUseCase _assistantUseCase;
  final EvaluateEmergencyBatteryUseCase _emergencyBatteryUseCase;
  final PredictNextContextUseCase _predictNextContextUseCase;
  final SensorHardwareDataSource _hardwareDataSource;
  final FirebaseSyncService _firebaseSyncService;

  Timer? _pollingTimer;
  bool _tickInProgress = false;
  CompositeContextMode? _lastLoggedMode;

  AppSettings get _settings => _ref.read(settingsViewModelProvider);

  Future<void> initializeSystem() async {
    if (state.initialized) return;

    await _firebaseSyncService.initialize();
    await _hardwareDataSource.startPassiveListeners();

    final recent = await _sensorRepository.getRecentSnapshots(
      limit: AppConstants.maxLiveChartSamples,
    );
    final history = await _historyRepository.getContextHistory(limit: 120);
    final analytics = await _analyticsRepository.getAnalyticsSummary();

    state = state.copyWith(
      initialized: true,
      recentSnapshots: recent,
      contextHistory: history,
      analyticsSummary: analytics,
    );

    await refreshCycle(forceLog: true);
    _schedulePolling();
  }

  Future<void> requestPermissions() async {
    await _hardwareDataSource.requestSensorPermissions();
    await refreshCycle();
  }

  void toggleMonitoring(bool enabled) {
    state = state.copyWith(isMonitoring: enabled);
    if (enabled) {
      _schedulePolling();
      refreshCycle();
    } else {
      _pollingTimer?.cancel();
    }
  }

  void onSettingsChanged(AppSettings? previous, AppSettings next) {
    if (!state.initialized) return;
    if (previous?.samplingIntervalMs != next.samplingIntervalMs) {
      _schedulePolling();
    }
    if (previous?.simulationMode != next.simulationMode ||
        previous?.simulationPreset != next.simulationPreset ||
        previous?.engineType != next.engineType ||
        previous?.manualOverrideEnabled != next.manualOverrideEnabled ||
        previous?.manualOverrideMode != next.manualOverrideMode ||
        previous?.autoApplyPolicies != next.autoApplyPolicies ||
        previous?.aiPredictionEnabled != next.aiPredictionEnabled ||
        previous?.autoPreloadPredictedPolicy !=
            next.autoPreloadPredictedPolicy ||
        previous?.autoApplyPredictedPolicy != next.autoApplyPredictedPolicy ||
        previous?.predictionConfidenceThreshold !=
            next.predictionConfidenceThreshold ||
        previous?.campusLocationEnabled != next.campusLocationEnabled ||
        previous?.simulateAtCampus != next.simulateAtCampus ||
        previous?.campusLatitude != next.campusLatitude ||
        previous?.campusLongitude != next.campusLongitude ||
        previous?.campusRadiusMeters != next.campusRadiusMeters) {
      refreshCycle(forceLog: true);
    }
  }

  void _schedulePolling() {
    _pollingTimer?.cancel();
    if (!state.isMonitoring) return;

    final activeInterval = state.activePolicyExecution?.policy.sensorIntervalMs;
    final intervalMs = activeInterval ?? _settings.samplingIntervalMs;
    _pollingTimer = Timer.periodic(
      Duration(milliseconds: intervalMs.clamp(800, 10000)),
      (_) => refreshCycle(),
    );
  }

  Future<void> refreshCycle({bool forceLog = false}) async {
    if (_tickInProgress) return;
    _tickInProgress = true;

    try {
      final settings = _settings;
      final snapshot = await _sensorRepository.collectCurrentSnapshot(
        simulated: settings.simulationMode,
        preset: settings.simulationPreset,
        campusLocationEnabled: settings.campusLocationEnabled,
        campusLatitude: settings.campusLatitude,
        campusLongitude: settings.campusLongitude,
        campusRadiusMeters: settings.campusRadiusMeters,
        simulateAtCampus: settings.simulateAtCampus,
      );
      await _sensorRepository.saveSnapshot(snapshot);

      final evaluation = _evaluateContextUseCase(
        snapshot,
        engineType: settings.engineType,
        manualOverrideMode:
            settings.manualOverrideEnabled ? settings.manualOverrideMode : null,
      );

      final modeChanged = _lastLoggedMode != evaluation.compositeMode;
      if (forceLog || modeChanged) {
        _lastLoggedMode = evaluation.compositeMode;
        await _historyRepository.saveEvaluation(
          evaluation,
          syncCloud: settings.firebaseSyncEnabled,
        );
      }

      PolicyExecutionResult? execution = state.activePolicyExecution;
      if (settings.autoApplyPolicies || settings.manualOverrideEnabled) {
        execution = await _applyPolicyUseCase(evaluation) ?? execution;
      }

      final emergencyPlan = _emergencyBatteryUseCase(snapshot);

      final recommendations = _recommendationsUseCase(
        snapshot: snapshot,
        evaluation: evaluation,
        activePolicy: execution?.policy,
      );

      final updatedSnapshots = [
        ...state.recentSnapshots,
        snapshot,
      ];
      if (updatedSnapshots.length > AppConstants.maxLiveChartSamples) {
        updatedSnapshots.removeRange(
          0,
          updatedSnapshots.length - AppConstants.maxLiveChartSamples,
        );
      }

      final history = forceLog || modeChanged
          ? await _historyRepository.getContextHistory(limit: 120)
          : state.contextHistory;
      final analytics = await _analyticsRepository.getAnalyticsSummary();
      final assistantInsight = _assistantUseCase(
        snapshot: snapshot,
        evaluation: evaluation,
        activePolicy: execution?.policy,
        analytics: analytics,
      );

      ContextPrediction? prediction;
      if (settings.aiPredictionEnabled) {
        prediction = await _runPrediction(
          settings: settings,
          currentEvaluation: evaluation,
          currentSnapshot: snapshot,
          history: history,
          isDemoRoutine: state.isDemoRoutineActive,
        );
        if (settings.autoApplyPredictedPolicy &&
            prediction.isPreloaded &&
            prediction.preloadedPolicy != null &&
            execution?.policy.id != prediction.preloadedPolicy!.id) {
          execution = await _policyRepository.applyPolicy(
            prediction.preloadedPolicy!,
          );
          _policyRepository.clearPreloadedPolicy();
          prediction = prediction.copyWith(
            isPreloaded: false,
            isAutoApplied: true,
          );
        }
      } else {
        _policyRepository.clearPreloadedPolicy();
      }

      final previousInterval = state.activePolicyExecution?.policy.sensorIntervalMs;
      state = state.copyWith(
        currentSnapshot: snapshot,
        recentSnapshots: updatedSnapshots,
        currentEvaluation: evaluation,
        contextHistory: history,
        activePolicyExecution: execution,
        recommendations: recommendations,
        analyticsSummary: analytics,
        assistantInsight: assistantInsight,
        currentPrediction: prediction,
        clearPrediction: !settings.aiPredictionEnabled,
        emergencyPlan: emergencyPlan,
        clearEmergencyPlan: emergencyPlan == null,
        isAccelLive: _hardwareDataSource.isAccelLive,
        isNoiseLive: _hardwareDataSource.isNoiseLive,
        isMicGranted: _hardwareDataSource.isMicGranted,
        isLocationGranted: _hardwareDataSource.isLocationGranted,
        isNativeBridgeConnected: _hardwareDataSource.isNativeBridgeConnected,
      );
      if (execution?.policy.sensorIntervalMs != previousInterval) {
        _schedulePolling();
      }
    } finally {
      _tickInProgress = false;
    }
  }

  Future<ContextPrediction> _runPrediction({
    required AppSettings settings,
    required ContextEvaluation? currentEvaluation,
    required SensorSnapshot? currentSnapshot,
    required List<ContextEvaluation> history,
    required bool isDemoRoutine,
  }) async {
    if (isDemoRoutine) {
      // Simulate 08:52 AM on a weekday while stationary before the 9:00 AM walk.
      final demoNow = DateTime(2026, 12, 4, 8, 52);
      final demoHistory = TemporalContextPredictor.buildMorningCommuteDemoHistory(
        anchorNow: demoNow,
      );
      final demoCurrent = demoHistory.last;
      return _predictNextContextUseCase(
        now: demoNow,
        currentEvaluation: demoCurrent,
        currentSnapshot: currentSnapshot,
        history: demoHistory,
        autoPreload: settings.autoPreloadPredictedPolicy,
        confidenceThreshold: settings.predictionConfidenceThreshold,
        isDemoSimulation: true,
      );
    }

    return _predictNextContextUseCase(
      now: DateTime.now(),
      currentEvaluation: currentEvaluation,
      currentSnapshot: currentSnapshot,
      history: history,
      autoPreload: settings.autoPreloadPredictedPolicy,
      confidenceThreshold: settings.predictionConfidenceThreshold,
      isDemoSimulation: false,
    );
  }

  Future<void> toggleDemoRoutine(bool enabled) async {
    state = state.copyWith(isDemoRoutineActive: enabled);
    final settings = _settings;
    if (!settings.aiPredictionEnabled) return;

    final prediction = await _runPrediction(
      settings: settings,
      currentEvaluation: state.currentEvaluation,
      currentSnapshot: state.currentSnapshot,
      history: state.contextHistory,
      isDemoRoutine: enabled,
    );
    state = state.copyWith(currentPrediction: prediction);
  }

  Future<void> activatePreloadedPolicy() async {
    final prediction = state.currentPrediction;
    final policy = prediction?.preloadedPolicy ?? _policyRepository.preloadedPolicy;
    if (policy == null) return;

    final execution = await _policyRepository.applyPolicy(policy);
    _policyRepository.clearPreloadedPolicy();
    state = state.copyWith(
      activePolicyExecution: execution,
      currentPrediction: prediction?.copyWith(
        isPreloaded: false,
        isAutoApplied: true,
      ),
    );
    _schedulePolling();
  }

  Future<void> activateEmergencyPlan() async {
    final plan = state.emergencyPlan;
    final targetMode = plan?.targetMode ?? CompositeContextMode.lowBatterySaver;
    await _ref.read(settingsViewModelProvider.notifier).setManualOverride(
          enabled: true,
          mode: targetMode,
        );
    final policies = await _policyRepository.getPolicies();
    final matching = policies
        .where((p) => p.isEnabled && p.targetMode == targetMode)
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));
    if (matching.isNotEmpty) {
      final exec = await _policyRepository.applyPolicy(matching.first);
      state = state.copyWith(activePolicyExecution: exec);
      _schedulePolling();
    }
    await refreshCycle(forceLog: true);
  }

  Future<ParsedVoiceCommand> executeVoiceCommand(String transcript) async {
    final parsed = VoiceCommandParser.parse(transcript);
    state = state.copyWith(lastVoiceFeedback: parsed.feedbackMessage);

    switch (parsed.intent) {
      case VoiceCommandIntent.activateTravelMode:
      case VoiceCommandIntent.enableFocusMode:
      case VoiceCommandIntent.enableCollegeMode:
      case VoiceCommandIntent.optimizeBattery:
        if (parsed.targetMode != null) {
          await _ref.read(settingsViewModelProvider.notifier).setManualOverride(
                enabled: true,
                mode: parsed.targetMode,
              );
          await refreshCycle(forceLog: true);
        }
        break;
      case VoiceCommandIntent.showRecommendations:
        state = state.copyWith(
          recommendationsFocusTick: state.recommendationsFocusTick + 1,
        );
        break;
      case VoiceCommandIntent.resetToAdaptive:
        await _ref
            .read(settingsViewModelProvider.notifier)
            .setManualOverride(enabled: false);
        await refreshCycle(forceLog: true);
        break;
      case VoiceCommandIntent.unknown:
        break;
    }
    return parsed;
  }

  Future<void> applyAssistantRecommendation() async {
    final insight = state.assistantInsight;
    if (insight == null) return;
    if (insight.targetBrightness != null) {
      await _hardwareDataSource
          .applyScreenBrightness(insight.targetBrightness!);
    }
    if (insight.recommendedMode != null) {
      await _ref.read(settingsViewModelProvider.notifier).setManualOverride(
            enabled: true,
            mode: insight.recommendedMode,
          );
    }
    await refreshCycle(forceLog: true);
  }

  Future<void> applyRecommendation(AiRecommendation recommendation) async {
    if (recommendation.targetBrightness != null) {
      await _hardwareDataSource
          .applyScreenBrightness(recommendation.targetBrightness!);
    }
    await _ref.read(settingsViewModelProvider.notifier).setManualOverride(
          enabled: true,
          mode: recommendation.recommendedMode,
        );
    state = state.copyWith(
      dismissedRecommendationIds: {
        ...state.dismissedRecommendationIds,
        recommendation.id,
      },
    );
    await refreshCycle(forceLog: true);
  }

  void dismissRecommendation(String id) {
    state = state.copyWith(
      dismissedRecommendationIds: {...state.dismissedRecommendationIds, id},
    );
  }

  Future<void> clearAllLogs() async {
    await _historyRepository.clearHistory();
    _policyRepository.clearPreloadedPolicy();
    final analytics = await _analyticsRepository.getAnalyticsSummary();
    ContextPrediction? prediction;
    if (_settings.aiPredictionEnabled) {
      prediction = await _runPrediction(
        settings: _settings,
        currentEvaluation: state.currentEvaluation,
        currentSnapshot: state.currentSnapshot,
        history: const [],
        isDemoRoutine: state.isDemoRoutineActive,
      );
    }
    state = state.copyWith(
      contextHistory: const [],
      recentSnapshots: const [],
      analyticsSummary: analytics,
      currentPrediction: prediction,
      clearPrediction: !_settings.aiPredictionEnabled,
    );
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
}
