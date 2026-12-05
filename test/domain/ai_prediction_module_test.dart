import 'package:contextos/core/platform/android_system_bridge.dart';
import 'package:contextos/data/datasources/firebase_sync_service.dart';
import 'package:contextos/data/datasources/local_database_service.dart';
import 'package:contextos/data/datasources/sensor_hardware_datasource.dart';
import 'package:contextos/data/engines/ml_lite_context_engine.dart';
import 'package:contextos/data/engines/rule_based_context_engine.dart';
import 'package:contextos/data/engines/temporal_context_predictor.dart';
import 'package:contextos/data/repositories/context_repositories_impl.dart';
import 'package:contextos/domain/entities/adaptive_policy.dart';
import 'package:contextos/domain/entities/context_prediction.dart';
import 'package:contextos/domain/entities/detected_context.dart';
import 'package:contextos/domain/entities/sensor_snapshot.dart';
import 'package:contextos/domain/usecases/apply_policy_usecase.dart';
import 'package:contextos/domain/usecases/predict_next_context_usecase.dart';
import 'package:contextos/presentation/widgets/ai_prediction_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _NoOpHardwareDataSource extends SensorHardwareDataSource {
  _NoOpHardwareDataSource()
      : super(systemBridge: AndroidSystemBridge());

  @override
  Future<bool> applyScreenBrightness(double brightness) async => true;
}

class _NoOpSystemBridge extends AndroidSystemBridge {
  @override
  Future<bool> setRingerMode(String mode) async => true;
}

SensorSnapshot _makeStationarySnapshot(DateTime timestamp) {
  return SensorSnapshot(
    timestamp: timestamp,
    batteryLevel: 85,
    isCharging: false,
    accelX: 0.02,
    accelY: 0.04,
    accelZ: 9.81,
    ambientNoiseDb: 36.0,
    networkType: NetworkConnectivityType.wifi,
    screenBrightness: 0.50,
    gpsEnabled: false,
    activityState: DeviceActivityState.active,
    cpuUsagePercent: 18.0,
    memoryUsagePercent: 44.0,
    runningBackgroundProcesses: 9,
  );
}

void main() {
  sqfliteFfiInit();

  group('TemporalContextPredictor (Lightweight On-Device ML)', () {
    test(
      'predicts Walking Mode at 8:52 AM before movement starts based on 9:00 AM routine',
      () {
        final predictor = TemporalContextPredictor();
        final now = DateTime(2026, 12, 4, 8, 52); // Friday 8:52 AM
        final history = TemporalContextPredictor.buildMorningCommuteDemoHistory(
          anchorNow: now,
        );

        final currentEval = ContextEvaluation(
          id: 'eval_now',
          timestamp: now,
          compositeMode: CompositeContextMode.quietFocus,
          atomicContexts: const {
            AtomicContext.stationary,
            AtomicContext.quietEnvironment,
            AtomicContext.connectedToWifi,
          },
          confidence: 0.91,
          engineType: ClassificationEngineType.mlLite,
          explanation: 'Currently stationary before commute',
          matchedRuleNames: const ['Quiet Environment Focus Rule'],
          batteryLevel: 85,
        );

        predictor.train(history);
        final prediction = predictor.predict(
          now: now,
          currentEvaluation: currentEval,
          currentSnapshot: _makeStationarySnapshot(now),
          history: history,
        );

        expect(prediction.predictedMode, CompositeContextMode.walking);
        expect(prediction.confidence, greaterThan(0.60));
        expect(prediction.confidence, lessThanOrEqualTo(1.0));
        expect(prediction.horizonMinutes, inInclusiveRange(1, 25));
        expect(prediction.topCandidates.length, 3);
        expect(
          prediction.topCandidates.first.mode,
          CompositeContextMode.walking,
        );
        expect(
          prediction.learnedRoutines
              .any((r) => r.mode == CompositeContextMode.walking),
          isTrue,
        );
      },
    );

    test('produces calibrated baseline prediction on cold start with empty history', () {
      final predictor = TemporalContextPredictor();
      final now = DateTime(2026, 12, 4, 8, 55);

      predictor.train(const []);
      final prediction = predictor.predict(
        now: now,
        currentEvaluation: null,
        currentSnapshot: _makeStationarySnapshot(now),
        history: const [],
      );

      expect(prediction.confidence, inInclusiveRange(0.05, 0.99));
      expect(prediction.topCandidates, isNotEmpty);
      expect(prediction.trainingSamplesCount, 0);
    });

    test('retrains automatically when predict is called with updated history of equal length', () {
      final predictor = TemporalContextPredictor();
      final now = DateTime(2026, 12, 4, 8, 52);

      List<ContextEvaluation> makeHistory(CompositeContextMode mode, String prefix) {
        return List.generate(5, (i) {
          final day = now.subtract(Duration(days: i + 1));
          return ContextEvaluation(
            id: '${prefix}_$i',
            timestamp: DateTime(day.year, day.month, day.day, 9, 0),
            compositeMode: mode,
            atomicContexts: const {AtomicContext.stationary},
            confidence: 0.9,
            engineType: ClassificationEngineType.mlLite,
            explanation: 'Routine $prefix',
            matchedRuleNames: const [],
            batteryLevel: 80,
          );
        });
      }

      final walkPrediction = predictor.predict(
        now: now,
        currentEvaluation: null,
        currentSnapshot: _makeStationarySnapshot(now),
        history: makeHistory(CompositeContextMode.walking, 'walk'),
      );
      expect(walkPrediction.predictedMode, CompositeContextMode.walking);

      final meetingPrediction = predictor.predict(
        now: now,
        currentEvaluation: null,
        currentSnapshot: _makeStationarySnapshot(now),
        history: makeHistory(CompositeContextMode.meeting, 'meet'),
      );
      expect(meetingPrediction.predictedMode, CompositeContextMode.meeting);
    });
  });

  group('PredictNextContextUseCase & Optimal Policy Preloading', () {
    late Database db;
    late LocalDatabaseService localDb;
    late PolicyRepositoryImpl policyRepo;

    setUp(() async {
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: LocalDatabaseService.onCreateDatabase,
          onUpgrade: LocalDatabaseService.onUpgradeDatabase,
        ),
      );
      localDb = LocalDatabaseService(injectedDb: db);
      policyRepo = PolicyRepositoryImpl(
        localDb: localDb,
        hardwareDataSource: _NoOpHardwareDataSource(),
        systemBridge: _NoOpSystemBridge(),
        firebaseSync: FirebaseSyncService(),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'preloads Smart Walking Policy before movement starts and consumes it on transition',
      () async {
        final predictor = TemporalContextPredictor();
        final predictUseCase = PredictNextContextUseCase(
          predictor: predictor,
          policyRepository: policyRepo,
        );
        final applyUseCase = ApplyPolicyUseCase(policyRepo);

        final now = DateTime(2026, 12, 4, 8, 52);
        final history =
            TemporalContextPredictor.buildMorningCommuteDemoHistory(
          anchorNow: now,
        );

        final stationaryEval = ContextEvaluation(
          id: 'eval_stationary',
          timestamp: now,
          compositeMode: CompositeContextMode.quietFocus,
          atomicContexts: const {
            AtomicContext.stationary,
            AtomicContext.quietEnvironment,
          },
          confidence: 0.90,
          engineType: ClassificationEngineType.ruleBased,
          explanation: 'Stationary prior to walk',
          matchedRuleNames: const ['Quiet Environment Focus Rule'],
          batteryLevel: 85,
        );

        final prediction = await predictUseCase(
          now: now,
          currentEvaluation: stationaryEval,
          currentSnapshot: _makeStationarySnapshot(now),
          history: history,
          autoPreload: true,
          confidenceThreshold: 0.60,
        );

        expect(prediction.predictedMode, CompositeContextMode.walking);
        expect(prediction.isPreloaded, isTrue);
        expect(prediction.preloadedPolicy, isNotNull);
        expect(
          prediction.preloadedPolicy!.targetMode,
          CompositeContextMode.walking,
        );
        expect(
          policyRepo.preloadedPolicy?.id,
          prediction.preloadedPolicy!.id,
        );

        // When movement actually starts at 9:00 AM, ApplyPolicyUseCase consumes preloaded policy.
        final walkingEval = ContextEvaluation(
          id: 'eval_walk_start',
          timestamp: DateTime(2026, 12, 4, 9, 0),
          compositeMode: CompositeContextMode.walking,
          atomicContexts: const {AtomicContext.walking},
          confidence: 0.92,
          engineType: ClassificationEngineType.ruleBased,
          explanation: 'Walking started',
          matchedRuleNames: const ['Walking Activity Rule'],
          batteryLevel: 84,
        );

        final execution = await applyUseCase(walkingEval);
        expect(execution, isNotNull);
        expect(execution!.policy.targetMode, CompositeContextMode.walking);
        expect(policyRepo.preloadedPolicy, isNull);
      },
    );

    test('skips preloading when confidence threshold is not met', () async {
      final predictor = TemporalContextPredictor();
      final predictUseCase = PredictNextContextUseCase(
        predictor: predictor,
        policyRepository: policyRepo,
      );

      final now = DateTime(2026, 12, 4, 8, 52);
      final prediction = await predictUseCase(
        now: now,
        currentEvaluation: null,
        currentSnapshot: _makeStationarySnapshot(now),
        history: const [],
        autoPreload: true,
        confidenceThreshold: 0.95,
      );

      expect(prediction.isPreloaded, isFalse);
      expect(policyRepo.preloadedPolicy, isNull);
    });
  });

  group('Classification Engines Walking Mode Support', () {
    test('RuleBased & ML engines classify Walking without GPS/Mobile as Walking Mode', () {
      final walkingSnapshot = SensorSnapshot(
        timestamp: DateTime(2026, 12, 4, 9, 0),
        batteryLevel: 76,
        isCharging: false,
        accelX: 1.6,
        accelY: 1.2,
        accelZ: 11.2,
        ambientNoiseDb: 54.0,
        networkType: NetworkConnectivityType.wifi,
        screenBrightness: 0.60,
        gpsEnabled: false,
        activityState: DeviceActivityState.active,
        cpuUsagePercent: 22.0,
        memoryUsagePercent: 48.0,
        runningBackgroundProcesses: 11,
      );

      final ruleEval = RuleBasedContextEngine().classify(walkingSnapshot);
      final mlEval = MlLiteContextEngine().classify(walkingSnapshot);

      expect(ruleEval.compositeMode, CompositeContextMode.walking);
      expect(mlEval.compositeMode, CompositeContextMode.walking);
    });
  });

  group('AiPredictionCard Widget', () {
    testWidgets('renders confidence percentage and preloaded policy banner',
        (tester) async {
      var activated = false;
      var toggledDemo = false;

      final policy = AdaptivePolicy(
        id: 'policy_walking_mode',
        name: 'Smart Walking Policy',
        description: 'Walking commute profile',
        targetMode: CompositeContextMode.walking,
        isEnabled: true,
        priority: 72,
        sensorIntervalMs: 2500,
        targetBrightness: 0.65,
        backgroundSyncEnabled: true,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.balanced,
        ringerProfile: RingerProfile.normal,
        cpuThrottlingEnabled: false,
        updatedAt: DateTime(2026, 12, 4, 8, 52),
      );

      final prediction = ContextPrediction(
        id: 'pred_1',
        predictedMode: CompositeContextMode.walking,
        confidence: 0.88,
        generatedAt: DateTime(2026, 12, 4, 8, 52),
        targetTime: DateTime(2026, 12, 4, 9, 0),
        horizonMinutes: 8,
        modelName: 'Temporal Softmax + Markov ML Predictor',
        rationale: 'Usually switches to Walking Mode around 9:00 AM.',
        topCandidates: const [
          PredictedModeScore(
            mode: CompositeContextMode.walking,
            confidence: 0.88,
          ),
          PredictedModeScore(
            mode: CompositeContextMode.meeting,
            confidence: 0.08,
          ),
          PredictedModeScore(
            mode: CompositeContextMode.normalBalanced,
            confidence: 0.04,
          ),
        ],
        featureSignals: const ['Window: 9:00 AM', 'Weekday schedule'],
        trainingSamplesCount: 26,
        preloadedPolicy: policy,
        isPreloaded: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AiPredictionCard(
                prediction: prediction,
                onActivatePreloaded: () => activated = true,
                onToggleDemoRoutine: (_) => toggledDemo = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('88% Confidence'), findsOneWidget);
      expect(find.text('Walking Mode'), findsAtLeastNWidgets(1));
      expect(
        find.text('Preloaded Walking Mode Policy'),
        findsOneWidget,
      );
      expect(find.text('STANDBY'), findsOneWidget);

      await tester.tap(find.text('Approve & Apply'));
      await tester.pump();
      expect(activated, isTrue);

      await tester.tap(find.text('Test 9 AM Walk Routine'));
      await tester.pump();
      expect(toggledDemo, isTrue);
    });
  });
}
