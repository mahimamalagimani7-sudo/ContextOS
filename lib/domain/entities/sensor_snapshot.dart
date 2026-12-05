import 'dart:math' as math;

/// Network transport detected on the device.
enum NetworkConnectivityType {
  wifi('Connected to WiFi'),
  mobile('Mobile Data'),
  offline('Offline');

  const NetworkConnectivityType(this.label);
  final String label;
}

/// High-level device activity state derived from screen interactivity,
/// power state, and motion.
enum DeviceActivityState {
  active('Active Use'),
  idle('Idle'),
  dozing('Power Save / Dozing'),
  chargingIdle('Charging Standby');

  const DeviceActivityState(this.label);
  final String label;
}

/// Unified multi-sensor reading captured at a single point in time.
class SensorSnapshot {
  const SensorSnapshot({
    required this.timestamp,
    required this.batteryLevel,
    required this.isCharging,
    required this.accelX,
    required this.accelY,
    required this.accelZ,
    required this.ambientNoiseDb,
    required this.networkType,
    required this.screenBrightness,
    required this.gpsEnabled,
    required this.activityState,
    required this.cpuUsagePercent,
    required this.memoryUsagePercent,
    required this.runningBackgroundProcesses,
    this.isSimulated = false,
    this.latitude,
    this.longitude,
    this.isAtCampus = false,
  });

  final DateTime timestamp;
  final int batteryLevel;
  final bool isCharging;
  final double accelX;
  final double accelY;
  final double accelZ;
  final double ambientNoiseDb;
  final NetworkConnectivityType networkType;

  /// Normalized brightness between 0.0 and 1.0.
  final double screenBrightness;
  final bool gpsEnabled;
  final DeviceActivityState activityState;
  final double cpuUsagePercent;
  final double memoryUsagePercent;
  final int runningBackgroundProcesses;
  final bool isSimulated;
  final double? latitude;
  final double? longitude;
  final bool isAtCampus;

  /// Total accelerometer vector magnitude including gravity (~9.81 m/s^2 at rest).
  double get accelMagnitude =>
      math.sqrt(accelX * accelX + accelY * accelY + accelZ * accelZ);

  /// Linear acceleration delta relative to standard Earth gravity.
  double get linearMotionDelta => (accelMagnitude - 9.81).abs();

  SensorSnapshot copyWith({
    DateTime? timestamp,
    int? batteryLevel,
    bool? isCharging,
    double? accelX,
    double? accelY,
    double? accelZ,
    double? ambientNoiseDb,
    NetworkConnectivityType? networkType,
    double? screenBrightness,
    bool? gpsEnabled,
    DeviceActivityState? activityState,
    double? cpuUsagePercent,
    double? memoryUsagePercent,
    int? runningBackgroundProcesses,
    bool? isSimulated,
    double? latitude,
    double? longitude,
    bool? isAtCampus,
  }) {
    return SensorSnapshot(
      timestamp: timestamp ?? this.timestamp,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isCharging: isCharging ?? this.isCharging,
      accelX: accelX ?? this.accelX,
      accelY: accelY ?? this.accelY,
      accelZ: accelZ ?? this.accelZ,
      ambientNoiseDb: ambientNoiseDb ?? this.ambientNoiseDb,
      networkType: networkType ?? this.networkType,
      screenBrightness: screenBrightness ?? this.screenBrightness,
      gpsEnabled: gpsEnabled ?? this.gpsEnabled,
      activityState: activityState ?? this.activityState,
      cpuUsagePercent: cpuUsagePercent ?? this.cpuUsagePercent,
      memoryUsagePercent: memoryUsagePercent ?? this.memoryUsagePercent,
      runningBackgroundProcesses:
          runningBackgroundProcesses ?? this.runningBackgroundProcesses,
      isSimulated: isSimulated ?? this.isSimulated,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isAtCampus: isAtCampus ?? this.isAtCampus,
    );
  }

  Map<String, dynamic> toMap() => {
        'timestamp': timestamp.toIso8601String(),
        'battery_level': batteryLevel,
        'is_charging': isCharging ? 1 : 0,
        'accel_x': accelX,
        'accel_y': accelY,
        'accel_z': accelZ,
        'ambient_noise_db': ambientNoiseDb,
        'network_type': networkType.name,
        'screen_brightness': screenBrightness,
        'gps_enabled': gpsEnabled ? 1 : 0,
        'activity_state': activityState.name,
        'cpu_usage_percent': cpuUsagePercent,
        'memory_usage_percent': memoryUsagePercent,
        'running_bg_processes': runningBackgroundProcesses,
        'is_simulated': isSimulated ? 1 : 0,
        'latitude': latitude,
        'longitude': longitude,
        'is_at_campus': isAtCampus ? 1 : 0,
      };

  factory SensorSnapshot.fromMap(Map<String, dynamic> map) {
    return SensorSnapshot(
      timestamp: DateTime.parse(map['timestamp'] as String),
      batteryLevel: (map['battery_level'] as num).toInt(),
      isCharging: (map['is_charging'] as num).toInt() == 1,
      accelX: (map['accel_x'] as num).toDouble(),
      accelY: (map['accel_y'] as num).toDouble(),
      accelZ: (map['accel_z'] as num).toDouble(),
      ambientNoiseDb: (map['ambient_noise_db'] as num).toDouble(),
      networkType: NetworkConnectivityType.values.firstWhere(
        (e) => e.name == map['network_type'],
        orElse: () => NetworkConnectivityType.offline,
      ),
      screenBrightness: (map['screen_brightness'] as num).toDouble(),
      gpsEnabled: (map['gps_enabled'] as num).toInt() == 1,
      activityState: DeviceActivityState.values.firstWhere(
        (e) => e.name == map['activity_state'],
        orElse: () => DeviceActivityState.active,
      ),
      cpuUsagePercent: (map['cpu_usage_percent'] as num).toDouble(),
      memoryUsagePercent: (map['memory_usage_percent'] as num).toDouble(),
      runningBackgroundProcesses:
          (map['running_bg_processes'] as num).toInt(),
      isSimulated: (map['is_simulated'] as num?)?.toInt() == 1,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      isAtCampus: (map['is_at_campus'] as num?)?.toInt() == 1,
    );
  }
}
