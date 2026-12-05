import 'package:contextos/data/datasources/local_database_service.dart';
import 'package:contextos/data/repositories/context_repositories_impl.dart';
import 'package:contextos/domain/entities/detected_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late LocalDatabaseService localDb;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: LocalDatabaseService.onCreateDatabase,
      ),
    );
    localDb = LocalDatabaseService(injectedDb: db);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds default adaptive policies on database creation', () async {
    final policies = await localDb.fetchPolicies();
    expect(policies.length, greaterThanOrEqualTo(6));
    expect(
      policies.any((p) => p.targetMode == CompositeContextMode.lowBatterySaver),
      isTrue,
    );
    expect(
      policies.any((p) => p.targetMode == CompositeContextMode.meeting),
      isTrue,
    );
  });

  test('persists context logs and computes analytics summary', () async {
    await localDb.insertContextLog(
      ContextEvaluation(
        id: 'eval_1',
        timestamp: DateTime(2026, 11, 30, 10, 0),
        compositeMode: CompositeContextMode.meeting,
        atomicContexts: const {
          AtomicContext.stationary,
          AtomicContext.quietEnvironment,
        },
        confidence: 0.92,
        engineType: ClassificationEngineType.ruleBased,
        explanation: 'Meeting rule matched',
        matchedRuleNames: const ['Meeting & Etiquette Rule'],
        batteryLevel: 72,
      ),
    );
    await localDb.insertContextLog(
      ContextEvaluation(
        id: 'eval_2',
        timestamp: DateTime(2026, 11, 30, 10, 15),
        compositeMode: CompositeContextMode.energySavingTravel,
        atomicContexts: const {
          AtomicContext.walking,
          AtomicContext.noisyEnvironment,
          AtomicContext.lowBattery,
        },
        confidence: 0.95,
        engineType: ClassificationEngineType.ruleBased,
        explanation: 'Energy Saving Travel rule matched',
        matchedRuleNames: const ['Energy Saving Travel Rule'],
        batteryLevel: 12,
      ),
    );

    final logs = await localDb.fetchContextLogs();
    expect(logs.length, 2);

    final analyticsRepo = AnalyticsRepositoryImpl(localDb: localDb);
    final summary = await analyticsRepo.getAnalyticsSummary();

    expect(summary.contextTransitionCount, 1);
    expect(summary.batterySavingsPercent, greaterThan(0));
    expect(
      summary.comparison.contextOsBatteryDrainPctPerHour,
      lessThan(summary.comparison.normalBatteryDrainPctPerHour),
    );
  });
}
