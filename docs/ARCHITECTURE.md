# ContextOS Architecture (Clean Architecture + MVVM)

ContextOS separates domain logic, data sources, and presentation state using Clean Architecture combined with MVVM over Riverpod.

## Directory Layout

```text
lib/
├── core/
│   ├── constants/        # Thresholds, DB version, channel constants
│   ├── platform/         # Android MethodChannel bridge (MainActivity.kt)
│   ├── theme/            # Material 3 Light & Dark themes
│   └── utils/            # Display formatters
├── domain/
│   ├── entities/         # Pure Dart immutable entities (SensorSnapshot, ContextEvaluation, ContextPrediction, EmergencyBatteryPlan, VoiceCommand, AdaptivePolicy, AnalyticsSummary, AppSettings)
│   ├── repositories/     # Abstract repository contracts
│   └── usecases/         # EvaluateContextUseCase, ApplyPolicyUseCase, GenerateRecommendationsUseCase, PredictNextContextUseCase, EvaluateEmergencyBatteryUseCase
├── data/
│   ├── datasources/      # LocalDatabaseService (SQLite), SensorHardwareDataSource, VoiceControlService, FirebaseSyncService
│   ├── engines/          # AtomicContextExtractor, RuleBasedContextEngine, MlLiteContextEngine, TemporalContextPredictor
│   └── repositories/     # Concrete repository implementations
└── presentation/
    ├── providers/        # Riverpod dependency injection providers
    ├── viewmodels/       # ContextOsViewModel, PolicyViewModel, SettingsViewModel
    ├── screens/          # 7 Material 3 screens + MainShellScreen (Executive Dashboard, Sensor Monitor, Context Engine, Policy Manager, Analytics & Green Score, Settings, Splash)
    └── widgets/          # AiPredictionCard, AiRecommendationPanel, SustainabilityScoreCard, EmergencyBatteryGuardianCard, VoiceControlSheet, charts & tiles
```

## Adaptive Pipeline Data Flow

1. `SensorHardwareDataSource` gathers 7 sensor streams + native Android telemetry via `AndroidSystemBridge` (`com.contextos.app/system`).
2. `EvaluateContextUseCase` delegates to either `RuleBasedContextEngine` or `MlLiteContextEngine` (or applies `ManualOverride`).
3. `ContextHistoryRepositoryImpl` persists transitions to SQLite (`context_logs`) and optionally syncs to Cloud Firestore & Firebase Analytics.
4. `PredictNextContextUseCase` trains `TemporalContextPredictor` (lightweight online Multinomial Softmax + Temporal Gaussian Kernel + First-Order Markov model) on historical `context_logs` to forecast the next context mode with confidence percentage and preloads the optimal `AdaptivePolicy` into standby before movement or transition starts.
5. `ApplyPolicyUseCase` consumes any preloaded standby policy (or resolves the highest-priority enabled `AdaptivePolicy` matching the detected `CompositeContextMode`) and enforces brightness, polling cadence, and ringer profile.
6. `ContextOsViewModel` publishes reactive state to the 7 Material 3 screens and recalculates `AnalyticsSummary` benchmarks (`Normal Mode vs ContextOS Mode`).
