import 'package:contextos/data/datasources/local_database_service.dart';
import 'package:contextos/data/engines/ml_lite_context_engine.dart';
import 'package:contextos/data/engines/rule_based_context_engine.dart';
import 'package:contextos/data/repositories/context_repositories_impl.dart';
import 'package:contextos/domain/entities/analytics_summary.dart';
import 'package:contextos/domain/entities/detected_context.dart';
import 'package:contextos/domain/entities/emergency_battery_plan.dart';
import 'package:contextos/domain/entities/sensor_snapshot.dart';
import 'package:contextos/domain/entities/voice_command.dart';
import 'package:contextos/domain/usecases/evaluate_emergency_battery_usecase.dart';
import 'package:contextos/domain/usecases/generate_recommendations_usecase.dart';
import 'package:contextos/presentation/widgets/ai_recommendation_panel.dart';
import 'package:contextos/presentation/widgets/emergency_battery_card.dart';
import 'package:contextos/presentation/widgets/sustainability_score_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

SensorSnapshot _snapshot({
  DateTime? timestamp,
  int batteryLevel = 72,
  bool isCharging = false,
  double accelX = 0.05,
  double accelY = 0.05,
  double accelZ = 9.81,
  double ambientNoiseDb = 40.0,
  NetworkConnectivityType networkType = NetworkConnectivityType.wifi,
  double screenBrightness = 0.75,
  bool gpsEnabled = false,
  bool isAtCampus = false,
}) {
  return SensorSnapshot(
    timestamp: timestamp ?? DateTime(2026, 12, 4, 10, 0), // Friday 10:00 AM
    batteryLevel: batteryLevel,
    isCharging: isCharging,
    accelX: accelX,
    accelY: accelY,
    accelZ: accelZ,
    ambientNoiseDb: ambientNoiseDb,
    networkType: networkType,
    screenBrightness: screenBrightness,
    gpsEnabled: gpsEnabled,
    activityState: DeviceActivityState.active,
    cpuUsagePercent: 28.0,
    memoryUsagePercent: 48.0,
    runningBackgroundProcesses: 14,
    isAtCampus: isAtCampus,
  );
}

void main() {
  sqfliteFfiInit();

  group('Student / College Mode', () {
    test('activates College Mode on weekday morning when stationary/walking at campus', () {
      final campusMorning = _snapshot(
        timestamp: DateTime(2026, 12, 4, 9, 45), // Friday 9:45 AM
        isAtCampus: true,
        ambientNoiseDb: 42.0,
      );

      final ruleEval = RuleBasedContextEngine().classify(campusMorning);
      final mlEval = MlLiteContextEngine().classify(campusMorning);

      expect(ruleEval.compositeMode, CompositeContextMode.collegeMode);
      expect(ruleEval.atomicContexts, contains(AtomicContext.atCampus));
      expect(mlEval.compositeMode, CompositeContextMode.collegeMode);
    });

    test('does not activate College Mode on weekends even at campus', () {
      final weekendCampus = _snapshot(
        timestamp: DateTime(2026, 12, 5, 10, 0), // Saturday 10:00 AM
        isAtCampus: true,
        ambientNoiseDb: 38.0,
      );

      final ruleEval = RuleBasedContextEngine().classify(weekendCampus);
      expect(ruleEval.compositeMode, isNot(CompositeContextMode.collegeMode));
    });
  });

  group('Emergency Battery Guardian (< 10%)', () {
    const guardian = EvaluateEmergencyBatteryUseCase();

    test('returns null when battery >= 10% or charging', () {
      expect(guardian(_snapshot(batteryLevel: 10, isCharging: false)), isNull);
      expect(guardian(_snapshot(batteryLevel: 5, isCharging: true)), isNull);
    });

    test('predicts remaining time and optimization plan when battery < 10%', () {
      final plan = guardian(
        _snapshot(
          batteryLevel: 7,
          isCharging: false,
          screenBrightness: 0.80,
          gpsEnabled: true,
          networkType: NetworkConnectivityType.mobile,
        ),
      );

      expect(plan, isNotNull);
      expect(plan!.currentBatteryPercent, 7);
      expect(plan.optimizedRemainingMinutes, greaterThan(plan.estimatedRemainingMinutes));
      expect(plan.expectedGainMinutes, greaterThan(0));
      expect(plan.recommendedActions, isNotEmpty);
      expect(plan.targetMode, CompositeContextMode.lowBatterySaver);
    });
  });

  group('Voice Control Layer Parser', () {
    test('parses all required voice commands accurately', () {
      final travel = VoiceCommandParser.parse('Activate Travel Mode');
      expect(travel.intent, VoiceCommandIntent.activateTravelMode);
      expect(travel.targetMode, CompositeContextMode.travel);

      final focus = VoiceCommandParser.parse('Enable Focus Mode');
      expect(focus.intent, VoiceCommandIntent.enableFocusMode);
      expect(focus.targetMode, CompositeContextMode.quietFocus);

      final battery = VoiceCommandParser.parse('Optimize Battery');
      expect(battery.intent, VoiceCommandIntent.optimizeBattery);
      expect(battery.targetMode, CompositeContextMode.lowBatterySaver);

      final recs = VoiceCommandParser.parse('Show Recommendations');
      expect(recs.intent, VoiceCommandIntent.showRecommendations);

      final college = VoiceCommandParser.parse('Activate College Mode');
      expect(college.intent, VoiceCommandIntent.enableCollegeMode);
      expect(college.targetMode, CompositeContextMode.collegeMode);
    });
  });

  group('AI Recommendation Panel & Sustainability Analytics', () {
    test('GenerateRecommendationsUseCase generates actionable brightness, sync & focus tips', () {
      final snap = _snapshot(
        screenBrightness: 0.85,
        isAtCampus: true,
        ambientNoiseDb: 40.0,
      );
      final eval = RuleBasedContextEngine().classify(snap);
      final recs = const GenerateRecommendationsUseCase()(
        snapshot: snap,
        evaluation: eval,
        activePolicy: null,
      );

      expect(recs.any((r) => r.benefitSummary.contains('12%')), isTrue);
      expect(recs.any((r) => r.benefitSummary.contains('40 min')), isTrue);
    });

    test('AnalyticsRepositoryImpl computes Green Score 0-100, transition freq, and per-mode savings', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: LocalDatabaseService.onCreateDatabase,
          onUpgrade: LocalDatabaseService.onUpgradeDatabase,
        ),
      );
      final localDb = LocalDatabaseService(injectedDb: db);

      await localDb.insertContextLog(
        ContextEvaluation(
          id: 'log_1',
          timestamp: DateTime(2026, 12, 4, 9, 0),
          compositeMode: CompositeContextMode.collegeMode,
          atomicContexts: const {AtomicContext.stationary, AtomicContext.atCampus},
          confidence: 0.92,
          engineType: ClassificationEngineType.ruleBased,
          explanation: 'College Mode',
          matchedRuleNames: const ['Student / College Campus Rule'],
          batteryLevel: 80,
        ),
      );
      await localDb.insertContextLog(
        ContextEvaluation(
          id: 'log_2',
          timestamp: DateTime(2026, 12, 4, 11, 0),
          compositeMode: CompositeContextMode.collegeMode,
          atomicContexts: const {AtomicContext.stationary, AtomicContext.atCampus},
          confidence: 0.90,
          engineType: ClassificationEngineType.ruleBased,
          explanation: 'College Mode',
          matchedRuleNames: const ['Student / College Campus Rule'],
          batteryLevel: 74,
        ),
      );

      final summary = await AnalyticsRepositoryImpl(localDb: localDb)
          .getAnalyticsSummary();
      await db.close();

      expect(summary.sustainability.greenScore, inInclusiveRange(0, 100));
      expect(summary.sustainability.dailyTrend.length, 6);
      expect(summary.sustainability.weeklyComparison.length, 7);
      expect(summary.mostCommonMode, CompositeContextMode.collegeMode);
      expect(summary.mostCommonModeSharePercent, closeTo(100.0, 0.1));
      expect(summary.batterySavedPerMode, isNotEmpty);
    });
  });

  group('Executive Dashboard Widgets', () {
    testWidgets('renders SustainabilityScoreCard, EmergencyBatteryGuardianCard, and AiRecommendationPanel', (tester) async {
      var emergencyActivated = false;
      var appliedRec = false;

      const sustainability = SustainabilityMetrics(
        greenScore: 86,
        batterySavedScore: 84,
        cpuReductionScore: 88,
        bgProcessReductionScore: 85,
        dailyTrend: [
          MetricTimePoint(label: '08h', normalValue: 48, contextOsValue: 76),
          MetricTimePoint(label: '12h', normalValue: 45, contextOsValue: 86),
        ],
        weeklyComparison: [
          MetricTimePoint(label: 'Mon', normalValue: 46, contextOsValue: 82),
          MetricTimePoint(label: 'Tue', normalValue: 45, contextOsValue: 86),
        ],
      );
      const comparison = PerformanceComparison(
        normalBatteryDrainPctPerHour: 12.0,
        contextOsBatteryDrainPctPerHour: 8.2,
        normalCpuUsagePct: 30.0,
        contextOsCpuUsagePct: 19.0,
        normalBgTasksPerMin: 18.0,
        contextOsBgTasksPerMin: 10.0,
      );
      const plan = EmergencyBatteryPlan(
        currentBatteryPercent: 7,
        estimatedRemainingMinutes: 20,
        optimizedRemainingMinutes: 36,
        expectedGainMinutes: 16,
        expectedGainPercent: 45,
        recommendedActions: ['Dim screen brightness to 18%'],
        targetMode: CompositeContextMode.lowBatterySaver,
        isCritical: true,
      );
      const rec = AiRecommendation(
        id: 'rec_1',
        title: 'Reduce screen brightness to 45%',
        rationale: 'Display luminance is high.',
        estimatedBatteryGainPercent: 12,
        estimatedBenefitText: 'Save 12% battery',
        recommendedMode: CompositeContextMode.lowBatterySaver,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const SustainabilityScoreCard(
                    sustainability: sustainability,
                    comparison: comparison,
                  ),
                  EmergencyBatteryGuardianCard(
                    plan: plan,
                    onActivatePlan: () => emergencyActivated = true,
                  ),
                  AiRecommendationPanel(
                    recommendations: const [rec],
                    onApply: (_) => appliedRec = true,
                    onDismiss: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('86'), findsOneWidget);
      expect(find.text('Green Score'), findsOneWidget);
      expect(find.text('EMERGENCY BATTERY GUARDIAN'), findsOneWidget);
      expect(find.text('Benefit: Save 12% battery'), findsOneWidget);

      final emergencyBtn = find.textContaining('Activate Emergency Plan');
      await tester.ensureVisible(emergencyBtn);
      await tester.tap(emergencyBtn);
      await tester.pump();
      expect(emergencyActivated, isTrue);

      final applyBtn = find.text('Apply');
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pump();
      expect(appliedRec, isTrue);
    });
  });
}
