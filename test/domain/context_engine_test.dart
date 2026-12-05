import 'package:contextos/data/engines/ml_lite_context_engine.dart';
import 'package:contextos/data/engines/rule_based_context_engine.dart';
import 'package:contextos/domain/entities/detected_context.dart';
import 'package:contextos/domain/entities/sensor_snapshot.dart';
import 'package:contextos/domain/usecases/evaluate_context_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

SensorSnapshot _makeSnapshot({
  int batteryLevel = 70,
  bool isCharging = false,
  double accelX = 0.05,
  double accelY = 0.05,
  double accelZ = 9.81,
  double ambientNoiseDb = 40.0,
  NetworkConnectivityType networkType = NetworkConnectivityType.wifi,
  double screenBrightness = 0.5,
  bool gpsEnabled = false,
  DeviceActivityState activityState = DeviceActivityState.active,
}) {
  return SensorSnapshot(
    timestamp: DateTime(2026, 11, 30, 12, 0),
    batteryLevel: batteryLevel,
    isCharging: isCharging,
    accelX: accelX,
    accelY: accelY,
    accelZ: accelZ,
    ambientNoiseDb: ambientNoiseDb,
    networkType: networkType,
    screenBrightness: screenBrightness,
    gpsEnabled: gpsEnabled,
    activityState: activityState,
    cpuUsagePercent: 20.0,
    memoryUsagePercent: 45.0,
    runningBackgroundProcesses: 10,
  );
}

void main() {
  late RuleBasedContextEngine ruleEngine;
  late MlLiteContextEngine mlEngine;
  late EvaluateContextUseCase useCase;

  setUp(() {
    ruleEngine = RuleBasedContextEngine();
    mlEngine = MlLiteContextEngine();
    useCase = EvaluateContextUseCase(
      ruleEngine: ruleEngine,
      mlEngine: mlEngine,
    );
  });

  group('RuleBasedContextEngine', () {
    test(
      'detects Energy Saving Travel Mode when Walking + Noisy + Battery < 15%',
      () {
        final snapshot = _makeSnapshot(
          batteryLevel: 12,
          isCharging: false,
          accelX: 1.8,
          accelY: 1.4,
          accelZ: 11.4,
          ambientNoiseDb: 78.0,
          networkType: NetworkConnectivityType.mobile,
          gpsEnabled: true,
        );

        final result = ruleEngine.classify(snapshot);

        expect(result.compositeMode, CompositeContextMode.energySavingTravel);
        expect(result.atomicContexts, contains(AtomicContext.walking));
        expect(result.atomicContexts, contains(AtomicContext.noisyEnvironment));
        expect(result.atomicContexts, contains(AtomicContext.lowBattery));
      },
    );

    test('detects Meeting Mode when Stationary + Quiet + Active Use', () {
      final snapshot = _makeSnapshot(
        batteryLevel: 65,
        accelX: 0.02,
        accelY: 0.04,
        accelZ: 9.81,
        ambientNoiseDb: 34.0,
      );

      final result = ruleEngine.classify(snapshot);

      expect(result.compositeMode, CompositeContextMode.meeting);
      expect(result.atomicContexts, contains(AtomicContext.stationary));
      expect(result.atomicContexts, contains(AtomicContext.quietEnvironment));
    });

    test('detects High Performance Mode when Charging + WiFi', () {
      final snapshot = _makeSnapshot(
        batteryLevel: 85,
        isCharging: true,
        networkType: NetworkConnectivityType.wifi,
      );

      final result = ruleEngine.classify(snapshot);

      expect(result.compositeMode, CompositeContextMode.highPerformance);
      expect(result.atomicContexts, contains(AtomicContext.charging));
      expect(result.atomicContexts, contains(AtomicContext.connectedToWifi));
    });
  });

  group('MlLiteContextEngine & EvaluateContextUseCase', () {
    test('ML classifier identifies Energy Saving Travel profile', () {
      final snapshot = _makeSnapshot(
        batteryLevel: 10,
        isCharging: false,
        accelX: 1.9,
        accelY: 1.2,
        accelZ: 11.3,
        ambientNoiseDb: 76.0,
        networkType: NetworkConnectivityType.mobile,
        gpsEnabled: true,
      );

      final result = useCase(
        snapshot,
        engineType: ClassificationEngineType.mlLite,
      );

      expect(result.engineType, ClassificationEngineType.mlLite);
      expect(result.compositeMode, CompositeContextMode.energySavingTravel);
      expect(result.confidence, greaterThan(0.5));
    });

    test('Manual override forces target composite mode', () {
      final snapshot = _makeSnapshot(batteryLevel: 90);
      final result = useCase(
        snapshot,
        engineType: ClassificationEngineType.ruleBased,
        manualOverrideMode: CompositeContextMode.lowBatterySaver,
      );

      expect(result.compositeMode, CompositeContextMode.lowBatterySaver);
      expect(result.confidence, 1.0);
      expect(result.matchedRuleNames, contains('Manual Override'));
    });
  });
}
