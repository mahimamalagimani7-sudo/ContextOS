import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/adaptive_policy.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';

/// SQLite persistence layer storing sensor telemetry, context transitions, and policies.
/// Falls back to an in-memory store on Web so the UI can also be previewed in Chrome.
class LocalDatabaseService {
  LocalDatabaseService({Database? injectedDb}) : _db = injectedDb;

  Database? _db;
  final List<SensorSnapshot> _memorySnapshots = [];
  final List<ContextEvaluation> _memoryLogs = [];
  List<AdaptivePolicy>? _memoryPolicies;

  bool get _useMemoryStore => kIsWeb && _db == null;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, AppConstants.databaseName);
    _db = await openDatabase(
      path,
      version: AppConstants.databaseVersion,
      onCreate: onCreateDatabase,
      onUpgrade: onUpgradeDatabase,
    );
    return _db!;
  }

  static Future<void> onUpgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      final walkingPolicy = defaultPolicies().firstWhere(
        (p) => p.targetMode == CompositeContextMode.walking,
      );
      await db.insert(
        'policies',
        walkingPolicy.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE sensor_snapshots ADD COLUMN latitude REAL');
      await db.execute('ALTER TABLE sensor_snapshots ADD COLUMN longitude REAL');
      await db.execute(
        'ALTER TABLE sensor_snapshots ADD COLUMN is_at_campus INTEGER NOT NULL DEFAULT 0',
      );
      final collegePolicy = defaultPolicies().firstWhere(
        (p) => p.targetMode == CompositeContextMode.collegeMode,
      );
      await db.insert(
        'policies',
        collegePolicy.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  static Future<void> onCreateDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE sensor_snapshots (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        battery_level INTEGER NOT NULL,
        is_charging INTEGER NOT NULL,
        accel_x REAL NOT NULL,
        accel_y REAL NOT NULL,
        accel_z REAL NOT NULL,
        ambient_noise_db REAL NOT NULL,
        network_type TEXT NOT NULL,
        screen_brightness REAL NOT NULL,
        gps_enabled INTEGER NOT NULL,
        activity_state TEXT NOT NULL,
        cpu_usage_percent REAL NOT NULL,
        memory_usage_percent REAL NOT NULL,
        running_bg_processes INTEGER NOT NULL,
        is_simulated INTEGER NOT NULL DEFAULT 0,
        latitude REAL,
        longitude REAL,
        is_at_campus INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE context_logs (
        id TEXT PRIMARY KEY,
        timestamp TEXT NOT NULL,
        composite_mode TEXT NOT NULL,
        atomic_contexts TEXT NOT NULL,
        confidence REAL NOT NULL,
        engine_type TEXT NOT NULL,
        explanation TEXT NOT NULL,
        matched_rules TEXT NOT NULL,
        battery_level INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE policies (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL,
        target_mode TEXT NOT NULL,
        is_enabled INTEGER NOT NULL,
        priority INTEGER NOT NULL,
        sensor_interval_ms INTEGER NOT NULL,
        target_brightness REAL,
        background_sync_enabled INTEGER NOT NULL,
        batch_network_sync INTEGER NOT NULL,
        gps_mode TEXT NOT NULL,
        ringer_profile TEXT NOT NULL,
        cpu_throttling_enabled INTEGER NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    for (final policy in defaultPolicies()) {
      await db.insert('policies', policy.toMap());
    }
  }

  static List<AdaptivePolicy> defaultPolicies() {
    final now = DateTime.now();
    return [
      AdaptivePolicy(
        id: 'policy_energy_saving_travel',
        name: 'Energy Saving Travel Policy',
        description:
            'Triggered when moving in noisy conditions with <15% battery. Maximizes endurance while preserving essential navigation.',
        targetMode: CompositeContextMode.energySavingTravel,
        isEnabled: true,
        priority: 100,
        sensorIntervalMs: 5000,
        targetBrightness: 0.25,
        backgroundSyncEnabled: false,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.lowPower,
        ringerProfile: RingerProfile.vibrate,
        cpuThrottlingEnabled: true,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_low_battery',
        name: 'Low Battery Saver Policy',
        description:
            'Reduces sensor update frequency, disables background sync, and lowers screen brightness.',
        targetMode: CompositeContextMode.lowBatterySaver,
        isEnabled: true,
        priority: 95,
        sensorIntervalMs: 5000,
        targetBrightness: 0.25,
        backgroundSyncEnabled: false,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.lowPower,
        ringerProfile: RingerProfile.normal,
        cpuThrottlingEnabled: true,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_meeting',
        name: 'Meeting Etiquette Policy',
        description:
            'Silences audible notifications, enables vibration, and softens screen brightness.',
        targetMode: CompositeContextMode.meeting,
        isEnabled: true,
        priority: 80,
        sensorIntervalMs: 3000,
        targetBrightness: 0.40,
        backgroundSyncEnabled: true,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.lowPower,
        ringerProfile: RingerProfile.vibrate,
        cpuThrottlingEnabled: false,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_travel',
        name: 'Smart Travel Policy',
        description:
            'Optimizes GPS polling and batches network synchronization to reduce cellular radio drain.',
        targetMode: CompositeContextMode.travel,
        isEnabled: true,
        priority: 75,
        sensorIntervalMs: 2500,
        targetBrightness: 0.65,
        backgroundSyncEnabled: true,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.balanced,
        ringerProfile: RingerProfile.normal,
        cpuThrottlingEnabled: false,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_walking_mode',
        name: 'Smart Walking Policy',
        description:
            'Preloads balanced GPS, outdoor-readable brightness, and batched network sync for walking commutes.',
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
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_college_mode',
        name: 'College Focus Policy',
        description:
            'Weekday morning campus profile: silences notifications, enables Focus Mode, throttles background distractions, and optimizes battery.',
        targetMode: CompositeContextMode.collegeMode,
        isEnabled: true,
        priority: 78,
        sensorIntervalMs: 3500,
        targetBrightness: 0.45,
        backgroundSyncEnabled: false,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.lowPower,
        ringerProfile: RingerProfile.silent,
        cpuThrottlingEnabled: true,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_high_performance',
        name: 'High Performance Policy',
        description:
            'Full telemetry resolution and unrestricted background sync while charging on WiFi.',
        targetMode: CompositeContextMode.highPerformance,
        isEnabled: true,
        priority: 70,
        sensorIntervalMs: 1000,
        targetBrightness: 0.85,
        backgroundSyncEnabled: true,
        batchNetworkSync: false,
        gpsMode: GpsOptimizationMode.highAccuracy,
        ringerProfile: RingerProfile.normal,
        cpuThrottlingEnabled: false,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_quiet_focus',
        name: 'Quiet Focus Policy',
        description:
            'Reduces background noise and polls sensors gently during quiet stationary periods.',
        targetMode: CompositeContextMode.quietFocus,
        isEnabled: true,
        priority: 60,
        sensorIntervalMs: 3500,
        targetBrightness: 0.50,
        backgroundSyncEnabled: true,
        batchNetworkSync: true,
        gpsMode: GpsOptimizationMode.lowPower,
        ringerProfile: RingerProfile.vibrate,
        cpuThrottlingEnabled: true,
        updatedAt: now,
      ),
      AdaptivePolicy(
        id: 'policy_normal_balanced',
        name: 'Normal Balanced Policy',
        description:
            'Default adaptive baseline balancing responsiveness and battery efficiency.',
        targetMode: CompositeContextMode.normalBalanced,
        isEnabled: true,
        priority: 10,
        sensorIntervalMs: 2000,
        targetBrightness: null,
        backgroundSyncEnabled: true,
        batchNetworkSync: false,
        gpsMode: GpsOptimizationMode.balanced,
        ringerProfile: RingerProfile.normal,
        cpuThrottlingEnabled: false,
        updatedAt: now,
      ),
    ];
  }

  Future<void> insertSensorSnapshot(SensorSnapshot snapshot) async {
    if (_useMemoryStore) {
      _memorySnapshots.add(snapshot);
      if (_memorySnapshots.length > 500) {
        _memorySnapshots.removeAt(0);
      }
      return;
    }
    final db = await database;
    await db.insert('sensor_snapshots', snapshot.toMap());
    // Keep table bounded to last 500 entries for mobile storage hygiene
    await db.rawDelete('''
      DELETE FROM sensor_snapshots
      WHERE id NOT IN (
        SELECT id FROM sensor_snapshots ORDER BY id DESC LIMIT 500
      )
    ''');
  }

  Future<List<SensorSnapshot>> fetchRecentSnapshots({int limit = 30}) async {
    if (_useMemoryStore) {
      final start =
          _memorySnapshots.length > limit ? _memorySnapshots.length - limit : 0;
      return _memorySnapshots.sublist(start);
    }
    final db = await database;
    final rows = await db.query(
      'sensor_snapshots',
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.map(SensorSnapshot.fromMap).toList().reversed.toList();
  }

  Future<void> insertContextLog(ContextEvaluation evaluation) async {
    if (_useMemoryStore) {
      _memoryLogs.removeWhere((e) => e.id == evaluation.id);
      _memoryLogs.insert(0, evaluation);
      return;
    }
    final db = await database;
    await db.insert(
      'context_logs',
      evaluation.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ContextEvaluation>> fetchContextLogs({int limit = 50}) async {
    if (_useMemoryStore) {
      return _memoryLogs.take(limit).toList();
    }
    final db = await database;
    final rows = await db.query(
      'context_logs',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return rows.map(ContextEvaluation.fromMap).toList();
  }

  Future<void> clearContextLogs() async {
    if (_useMemoryStore) {
      _memoryLogs.clear();
      _memorySnapshots.clear();
      return;
    }
    final db = await database;
    await db.delete('context_logs');
    await db.delete('sensor_snapshots');
  }

  Future<List<AdaptivePolicy>> fetchPolicies() async {
    if (_useMemoryStore) {
      _memoryPolicies ??= defaultPolicies();
      final copy = [..._memoryPolicies!]
        ..sort((a, b) => b.priority.compareTo(a.priority));
      return copy;
    }
    final db = await database;
    final rows = await db.query('policies', orderBy: 'priority DESC');
    return rows.map(AdaptivePolicy.fromMap).toList();
  }

  Future<void> upsertPolicy(AdaptivePolicy policy) async {
    if (_useMemoryStore) {
      _memoryPolicies ??= defaultPolicies();
      _memoryPolicies!.removeWhere((p) => p.id == policy.id);
      _memoryPolicies!.add(policy);
      return;
    }
    final db = await database;
    await db.insert(
      'policies',
      policy.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePolicy(String id) async {
    if (_useMemoryStore) {
      _memoryPolicies?.removeWhere((p) => p.id == id);
      return;
    }
    final db = await database;
    await db.delete('policies', where: 'id = ?', whereArgs: [id]);
  }
}
