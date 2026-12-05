import 'detected_context.dart';

enum GpsOptimizationMode {
  highAccuracy('High Accuracy'),
  balanced('Balanced Power'),
  lowPower('Low Power / Throttled');

  const GpsOptimizationMode(this.label);
  final String label;
}

enum RingerProfile {
  normal('Normal'),
  vibrate('Vibrate Only'),
  silent('Silent (DND)');

  const RingerProfile(this.label);
  final String label;
}

/// Policy defining how smartphone subsystems adapt to a detected context.
class AdaptivePolicy {
  const AdaptivePolicy({
    required this.id,
    required this.name,
    required this.description,
    required this.targetMode,
    required this.isEnabled,
    required this.priority,
    required this.sensorIntervalMs,
    required this.targetBrightness,
    required this.backgroundSyncEnabled,
    required this.batchNetworkSync,
    required this.gpsMode,
    required this.ringerProfile,
    required this.cpuThrottlingEnabled,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final CompositeContextMode targetMode;
  final bool isEnabled;
  final int priority;
  final int sensorIntervalMs;

  /// Null means leave user brightness untouched; otherwise 0.0 - 1.0.
  final double? targetBrightness;
  final bool backgroundSyncEnabled;
  final bool batchNetworkSync;
  final GpsOptimizationMode gpsMode;
  final RingerProfile ringerProfile;
  final bool cpuThrottlingEnabled;
  final DateTime updatedAt;

  List<String> get actionSummary {
    if (targetMode == CompositeContextMode.collegeMode) {
      return [
        ringerProfile == RingerProfile.silent
            ? 'Silence Non-Essential Notifications'
            : 'Ringer: ${ringerProfile.label}',
        'Enable Focus Mode',
        'Optimize Battery Usage',
        backgroundSyncEnabled
            ? 'Background Sync: Batched'
            : 'Restrict Background Sync & Apps',
        if (targetBrightness != null)
          'Brightness: ${(targetBrightness! * 100).round()}%',
        'GPS: ${gpsMode.label}',
      ];
    }

    final actions = <String>[
      'Sensor polling: ${(sensorIntervalMs / 1000).toStringAsFixed(1)}s',
      if (targetBrightness != null)
        'Screen brightness: ${(targetBrightness! * 100).round()}%',
      backgroundSyncEnabled
          ? (batchNetworkSync
              ? 'Network sync: Batched'
              : 'Network sync: Real-time')
          : 'Background sync: Disabled',
      'GPS: ${gpsMode.label}',
      'Ringer: ${ringerProfile.label}',
      if (cpuThrottlingEnabled) 'CPU governor: Power-efficient',
    ];
    return actions;
  }

  AdaptivePolicy copyWith({
    String? id,
    String? name,
    String? description,
    CompositeContextMode? targetMode,
    bool? isEnabled,
    int? priority,
    int? sensorIntervalMs,
    double? targetBrightness,
    bool clearTargetBrightness = false,
    bool? backgroundSyncEnabled,
    bool? batchNetworkSync,
    GpsOptimizationMode? gpsMode,
    RingerProfile? ringerProfile,
    bool? cpuThrottlingEnabled,
    DateTime? updatedAt,
  }) {
    return AdaptivePolicy(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      targetMode: targetMode ?? this.targetMode,
      isEnabled: isEnabled ?? this.isEnabled,
      priority: priority ?? this.priority,
      sensorIntervalMs: sensorIntervalMs ?? this.sensorIntervalMs,
      targetBrightness: clearTargetBrightness
          ? null
          : (targetBrightness ?? this.targetBrightness),
      backgroundSyncEnabled:
          backgroundSyncEnabled ?? this.backgroundSyncEnabled,
      batchNetworkSync: batchNetworkSync ?? this.batchNetworkSync,
      gpsMode: gpsMode ?? this.gpsMode,
      ringerProfile: ringerProfile ?? this.ringerProfile,
      cpuThrottlingEnabled: cpuThrottlingEnabled ?? this.cpuThrottlingEnabled,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'target_mode': targetMode.name,
        'is_enabled': isEnabled ? 1 : 0,
        'priority': priority,
        'sensor_interval_ms': sensorIntervalMs,
        'target_brightness': targetBrightness,
        'background_sync_enabled': backgroundSyncEnabled ? 1 : 0,
        'batch_network_sync': batchNetworkSync ? 1 : 0,
        'gps_mode': gpsMode.name,
        'ringer_profile': ringerProfile.name,
        'cpu_throttling_enabled': cpuThrottlingEnabled ? 1 : 0,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory AdaptivePolicy.fromMap(Map<String, dynamic> map) {
    return AdaptivePolicy(
      id: map['id'] as String,
      name: map['name'] as String,
      description: map['description'] as String,
      targetMode: CompositeContextMode.values.firstWhere(
        (e) => e.name == map['target_mode'],
        orElse: () => CompositeContextMode.normalBalanced,
      ),
      isEnabled: (map['is_enabled'] as num).toInt() == 1,
      priority: (map['priority'] as num).toInt(),
      sensorIntervalMs: (map['sensor_interval_ms'] as num).toInt(),
      targetBrightness: (map['target_brightness'] as num?)?.toDouble(),
      backgroundSyncEnabled:
          (map['background_sync_enabled'] as num).toInt() == 1,
      batchNetworkSync: (map['batch_network_sync'] as num).toInt() == 1,
      gpsMode: GpsOptimizationMode.values.firstWhere(
        (e) => e.name == map['gps_mode'],
        orElse: () => GpsOptimizationMode.balanced,
      ),
      ringerProfile: RingerProfile.values.firstWhere(
        (e) => e.name == map['ringer_profile'],
        orElse: () => RingerProfile.normal,
      ),
      cpuThrottlingEnabled:
          (map['cpu_throttling_enabled'] as num).toInt() == 1,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

/// Result of applying an adaptive policy to the device.
class PolicyExecutionResult {
  const PolicyExecutionResult({
    required this.policy,
    required this.appliedAt,
    required this.brightnessApplied,
    required this.ringerApplied,
    required this.notes,
  });

  final AdaptivePolicy policy;
  final DateTime appliedAt;
  final bool brightnessApplied;
  final bool ringerApplied;
  final String notes;
}
