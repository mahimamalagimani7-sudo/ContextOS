import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/platform/android_system_bridge.dart';
import '../../data/datasources/firebase_sync_service.dart';
import '../../data/datasources/local_database_service.dart';
import '../../data/datasources/sensor_hardware_datasource.dart';
import '../../data/datasources/voice_control_service.dart';
import '../../data/engines/ml_lite_context_engine.dart';
import '../../data/engines/rule_based_context_engine.dart';
import '../../data/engines/temporal_context_predictor.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/context_repositories_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/context_repositories.dart';
import '../../domain/usecases/apply_policy_usecase.dart';
import '../../domain/usecases/evaluate_context_assistant_usecase.dart';
import '../../domain/usecases/evaluate_context_usecase.dart';
import '../../domain/usecases/evaluate_emergency_battery_usecase.dart';
import '../../domain/usecases/generate_recommendations_usecase.dart';
import '../../domain/usecases/predict_next_context_usecase.dart';

final androidSystemBridgeProvider = Provider<AndroidSystemBridge>((ref) {
  return AndroidSystemBridge();
});

final localDatabaseServiceProvider = Provider<LocalDatabaseService>((ref) {
  return LocalDatabaseService();
});

final firebaseSyncServiceProvider = Provider<FirebaseSyncService>((ref) {
  return FirebaseSyncService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    firebaseSync: ref.watch(firebaseSyncServiceProvider),
  );
});

final sensorHardwareDataSourceProvider =
    Provider<SensorHardwareDataSource>((ref) {
  final ds = SensorHardwareDataSource(
    systemBridge: ref.watch(androidSystemBridgeProvider),
  );
  ref.onDispose(ds.dispose);
  return ds;
});

final sensorRepositoryProvider = Provider<SensorRepository>((ref) {
  return SensorRepositoryImpl(
    hardwareDataSource: ref.watch(sensorHardwareDataSourceProvider),
    localDb: ref.watch(localDatabaseServiceProvider),
  );
});

final contextHistoryRepositoryProvider =
    Provider<ContextHistoryRepository>((ref) {
  return ContextHistoryRepositoryImpl(
    localDb: ref.watch(localDatabaseServiceProvider),
    firebaseSync: ref.watch(firebaseSyncServiceProvider),
  );
});

final policyRepositoryProvider = Provider<PolicyRepository>((ref) {
  return PolicyRepositoryImpl(
    localDb: ref.watch(localDatabaseServiceProvider),
    hardwareDataSource: ref.watch(sensorHardwareDataSourceProvider),
    systemBridge: ref.watch(androidSystemBridgeProvider),
    firebaseSync: ref.watch(firebaseSyncServiceProvider),
  );
});

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  return AnalyticsRepositoryImpl(
    localDb: ref.watch(localDatabaseServiceProvider),
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepositoryImpl();
});

final ruleBasedEngineProvider = Provider<RuleBasedContextEngine>((ref) {
  return RuleBasedContextEngine();
});

final mlLiteEngineProvider = Provider<MlLiteContextEngine>((ref) {
  return MlLiteContextEngine();
});

final evaluateContextUseCaseProvider = Provider<EvaluateContextUseCase>((ref) {
  return EvaluateContextUseCase(
    ruleEngine: ref.watch(ruleBasedEngineProvider),
    mlEngine: ref.watch(mlLiteEngineProvider),
  );
});

final applyPolicyUseCaseProvider = Provider<ApplyPolicyUseCase>((ref) {
  return ApplyPolicyUseCase(ref.watch(policyRepositoryProvider));
});

final generateRecommendationsUseCaseProvider =
    Provider<GenerateRecommendationsUseCase>((ref) {
  return const GenerateRecommendationsUseCase();
});

final evaluateContextAssistantUseCaseProvider =
    Provider<EvaluateContextAssistantUseCase>((ref) {
  return const EvaluateContextAssistantUseCase();
});

final evaluateEmergencyBatteryUseCaseProvider =
    Provider<EvaluateEmergencyBatteryUseCase>((ref) {
  return const EvaluateEmergencyBatteryUseCase();
});

final temporalContextPredictorProvider =
    Provider<TemporalContextPredictor>((ref) {
  return TemporalContextPredictor();
});

final predictNextContextUseCaseProvider =
    Provider<PredictNextContextUseCase>((ref) {
  return PredictNextContextUseCase(
    predictor: ref.watch(temporalContextPredictorProvider),
    policyRepository: ref.watch(policyRepositoryProvider),
  );
});

final voiceControlServiceProvider = Provider<VoiceControlService>((ref) {
  final service = VoiceControlService();
  ref.onDispose(service.stopListening);
  return service;
});
