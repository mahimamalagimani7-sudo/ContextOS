import 'dart:async';
import 'dart:math' as math;
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:noise_meter/noise_meter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/platform/android_system_bridge.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/sensor_snapshot.dart';

/// Collects live hardware telemetry from Android sensors with safe fallbacks
/// and deterministic/dynamic simulation modes for testing.
class SensorHardwareDataSource {
  SensorHardwareDataSource({
    Battery? battery,
    Connectivity? connectivity,
    ScreenBrightness? screenBrightness,
    AndroidSystemBridge? systemBridge,
  })  : _battery = battery ?? Battery(),
        _connectivity = connectivity ?? Connectivity(),
        _screenBrightness = screenBrightness ?? ScreenBrightness(),
        _systemBridge = systemBridge ?? AndroidSystemBridge();

  final Battery _battery;
  final Connectivity _connectivity;
  final ScreenBrightness _screenBrightness;
  final AndroidSystemBridge _systemBridge;

  final math.Random _rng = math.Random();
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<NoiseReading>? _noiseSub;

  double _latestAccelX = 0.08;
  double _latestAccelY = 0.12;
  double _latestAccelZ = 9.81;
  double _latestNoiseDb = 42.0;
  DateTime? _lastAccelEventAt;
  DateTime? _lastNoiseEventAt;
  DateTime? _lastGpsFixAttemptAt;
  double? _cachedLat;
  double? _cachedLng;
  bool _micGranted = false;
  bool _locationGranted = false;
  bool _nativeBridgeConnected = false;
  int _simTick = 0;

  bool get isAccelLive =>
      _lastAccelEventAt != null &&
      DateTime.now().difference(_lastAccelEventAt!).inSeconds < 10;

  bool get isNoiseLive =>
      _lastNoiseEventAt != null &&
      DateTime.now().difference(_lastNoiseEventAt!).inSeconds < 10;

  bool get isMicGranted => _micGranted;
  bool get isLocationGranted => _locationGranted;
  bool get isNativeBridgeConnected => _nativeBridgeConnected;

  Future<void> startPassiveListeners() async {
    if (_accelSub == null) {
      try {
        _accelSub = accelerometerEventStream().listen(
          (event) {
            _latestAccelX = event.x;
            _latestAccelY = event.y;
            _latestAccelZ = event.z;
            _lastAccelEventAt = DateTime.now();
          },
          onError: (_) {},
        );
      } catch (_) {}
    }

    try {
      final micStatus = await Permission.microphone.status;
      _micGranted = micStatus.isGranted;
      if (_micGranted && _noiseSub == null) {
        final noiseMeter = NoiseMeter();
        _noiseSub = noiseMeter.noise.listen(
          (reading) {
            if (reading.meanDecibel.isFinite && reading.meanDecibel > 0) {
              _latestNoiseDb = reading.meanDecibel.clamp(20.0, 115.0);
              _lastNoiseEventAt = DateTime.now();
            }
          },
          onError: (_) {
            _noiseSub?.cancel();
            _noiseSub = null;
          },
        );
      }
    } catch (_) {}

    try {
      final locPerm = await Geolocator.checkPermission();
      _locationGranted = locPerm == LocationPermission.whileInUse ||
          locPerm == LocationPermission.always;
    } catch (_) {}
  }

  Future<void> requestSensorPermissions() async {
    try {
      final statuses = await [
        Permission.microphone,
        Permission.locationWhenInUse,
        Permission.activityRecognition,
      ].request();
      _micGranted = statuses[Permission.microphone]?.isGranted ?? _micGranted;
      _locationGranted =
          statuses[Permission.locationWhenInUse]?.isGranted ?? _locationGranted;
      await startPassiveListeners();
    } catch (_) {}
  }

  Future<SensorSnapshot> collectSnapshot({
    required bool simulated,
    required SimulationPreset preset,
    bool campusLocationEnabled = true,
    double campusLatitude = 12.9716,
    double campusLongitude = 77.5946,
    double campusRadiusMeters = 500.0,
    bool simulateAtCampus = false,
  }) async {
    if (simulated) {
      return _buildSimulatedSnapshot(
        preset,
        campusLocationEnabled: campusLocationEnabled,
        campusLatitude: campusLatitude,
        campusLongitude: campusLongitude,
        simulateAtCampus: simulateAtCampus,
      );
    }

    await startPassiveListeners();

    final telemetry = await _systemBridge.getDeviceMetrics();
    _nativeBridgeConnected = telemetry.isNativeConnected;

    int batteryLevel = telemetry.batteryLevel ?? 74;
    bool isCharging = telemetry.isCharging ?? false;
    try {
      batteryLevel = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      isCharging = state == BatteryState.charging || state == BatteryState.full;
    } catch (_) {}

    NetworkConnectivityType netType = NetworkConnectivityType.wifi;
    try {
      final results = await _connectivity.checkConnectivity();
      if (results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet)) {
        netType = NetworkConnectivityType.wifi;
      } else if (results.contains(ConnectivityResult.mobile)) {
        netType = NetworkConnectivityType.mobile;
      } else if (results.contains(ConnectivityResult.none)) {
        netType = NetworkConnectivityType.offline;
      }
    } catch (_) {}

    double brightness = 0.55;
    try {
      brightness = (await _screenBrightness.current).clamp(0.05, 1.0);
    } catch (_) {}

    bool gpsEnabled = false;
    double? lat = _cachedLat;
    double? lng = _cachedLng;
    var atCampus = campusLocationEnabled && simulateAtCampus;
    try {
      gpsEnabled = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      _locationGranted = perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always;
      if (gpsEnabled && _locationGranted) {
        var pos = await Geolocator.getLastKnownPosition();
        final now = DateTime.now();
        final shouldFetchCurrent = pos == null &&
            (_lastGpsFixAttemptAt == null ||
                now.difference(_lastGpsFixAttemptAt!).inSeconds >= 15);
        if (shouldFetchCurrent) {
          _lastGpsFixAttemptAt = now;
          try {
            pos = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.low,
              timeLimit: const Duration(seconds: 2),
            );
          } catch (_) {}
        }
        if (pos != null) {
          lat = pos.latitude;
          lng = pos.longitude;
          _cachedLat = lat;
          _cachedLng = lng;
          if (campusLocationEnabled && !atCampus) {
            final dist = _distanceMeters(
              lat,
              lng,
              campusLatitude,
              campusLongitude,
            );
            atCampus = dist <= campusRadiusMeters;
          }
        }
      }
    } catch (_) {}

    final activityState = isCharging && !telemetry.isInteractive
        ? DeviceActivityState.chargingIdle
        : telemetry.isPowerSaveMode
            ? DeviceActivityState.dozing
            : telemetry.isInteractive
                ? DeviceActivityState.active
                : DeviceActivityState.idle;

    return SensorSnapshot(
      timestamp: DateTime.now(),
      batteryLevel: batteryLevel,
      isCharging: isCharging,
      accelX: _latestAccelX,
      accelY: _latestAccelY,
      accelZ: _latestAccelZ,
      ambientNoiseDb: _latestNoiseDb,
      networkType: netType,
      screenBrightness: brightness,
      gpsEnabled: gpsEnabled,
      activityState: activityState,
      cpuUsagePercent: telemetry.cpuUsagePercent,
      memoryUsagePercent: telemetry.memoryUsagePercent,
      runningBackgroundProcesses: telemetry.runningProcesses,
      isSimulated: false,
      latitude: lat,
      longitude: lng,
      isAtCampus: atCampus,
    );
  }

  static double _distanceMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = _deg2Rad(lat2 - lat1);
    final dLon = _deg2Rad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2Rad(lat1)) *
            math.cos(_deg2Rad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  static double _deg2Rad(double deg) => deg * (math.pi / 180.0);

  Future<bool> applyScreenBrightness(double brightness) async {
    try {
      await _screenBrightness.setScreenBrightness(brightness.clamp(0.05, 1.0));
      return true;
    } catch (_) {
      return false;
    }
  }

  SensorSnapshot _buildSimulatedSnapshot(
    SimulationPreset preset, {
    bool campusLocationEnabled = true,
    double campusLatitude = 12.9716,
    double campusLongitude = 77.5946,
    bool simulateAtCampus = false,
  }) {
    _simTick++;
    final effectivePreset = preset == SimulationPreset.autoCycle
        ? SimulationPreset.values[1 + ((_simTick ~/ 6) % (SimulationPreset.values.length - 1))]
        : preset;

    final jitter = (_rng.nextDouble() - 0.5) * 0.4;
    final campusFlag = campusLocationEnabled && simulateAtCampus;

    switch (effectivePreset) {
      case SimulationPreset.energySavingTravel:
        return SensorSnapshot(
          timestamp: DateTime.now(),
          batteryLevel: 12,
          isCharging: false,
          accelX: 1.8 + jitter,
          accelY: 1.4,
          accelZ: 11.4,
          ambientNoiseDb: 78.5 + (_rng.nextDouble() * 6),
          networkType: NetworkConnectivityType.mobile,
          screenBrightness: 0.65,
          gpsEnabled: true,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 32.0 + _rng.nextDouble() * 8,
          memoryUsagePercent: 58.0,
          runningBackgroundProcesses: 16,
          isSimulated: true,
          isAtCampus: campusFlag,
        );
      case SimulationPreset.meeting:
        return SensorSnapshot(
          timestamp: DateTime.now(),
          batteryLevel: 68,
          isCharging: false,
          accelX: 0.04 + jitter * 0.1,
          accelY: 0.06,
          accelZ: 9.81,
          ambientNoiseDb: 33.0 + (_rng.nextDouble() * 4),
          networkType: NetworkConnectivityType.wifi,
          screenBrightness: 0.52,
          gpsEnabled: false,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 14.0 + _rng.nextDouble() * 4,
          memoryUsagePercent: 42.0,
          runningBackgroundProcesses: 9,
          isSimulated: true,
          isAtCampus: campusFlag,
        );
      case SimulationPreset.travel:
        return SensorSnapshot(
          timestamp: DateTime.now(),
          batteryLevel: 56,
          isCharging: false,
          accelX: 1.7 + jitter,
          accelY: 1.2,
          accelZ: 11.2,
          ambientNoiseDb: 63.0 + (_rng.nextDouble() * 7),
          networkType: NetworkConnectivityType.mobile,
          screenBrightness: 0.78,
          gpsEnabled: true,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 29.0 + _rng.nextDouble() * 6,
          memoryUsagePercent: 54.0,
          runningBackgroundProcesses: 15,
          isSimulated: true,
          isAtCampus: campusFlag,
        );
      case SimulationPreset.collegeCampus:
        final now = DateTime.now();
        // Force a weekday 10:00 AM lecture/campus timestamp so College Mode triggers deterministically in demo.
        final campusMorning = DateTime(
          now.year,
          now.month,
          now.day - (now.weekday > 5 ? now.weekday - 5 : 0),
          10,
          15,
        );
        return SensorSnapshot(
          timestamp: campusMorning,
          batteryLevel: 76,
          isCharging: false,
          accelX: 0.12 + jitter * 0.2,
          accelY: 0.10,
          accelZ: 9.82,
          ambientNoiseDb: 41.0 + (_rng.nextDouble() * 5),
          networkType: NetworkConnectivityType.wifi,
          screenBrightness: 0.68,
          gpsEnabled: true,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 20.0 + _rng.nextDouble() * 5,
          memoryUsagePercent: 46.0,
          runningBackgroundProcesses: 14,
          isSimulated: true,
          latitude: campusLatitude,
          longitude: campusLongitude,
          isAtCampus: true,
        );
      case SimulationPreset.emergencyBattery:
        return SensorSnapshot(
          timestamp: DateTime.now(),
          batteryLevel: 7,
          isCharging: false,
          accelX: 0.22 + jitter * 0.2,
          accelY: 0.14,
          accelZ: 9.83,
          ambientNoiseDb: 51.0 + (_rng.nextDouble() * 5),
          networkType: NetworkConnectivityType.mobile,
          screenBrightness: 0.72,
          gpsEnabled: true,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 31.0 + _rng.nextDouble() * 6,
          memoryUsagePercent: 59.0,
          runningBackgroundProcesses: 17,
          isSimulated: true,
          isAtCampus: campusFlag,
        );
      case SimulationPreset.chargingHighPerf:
        return SensorSnapshot(
          timestamp: DateTime.now(),
          batteryLevel: 84,
          isCharging: true,
          accelX: 0.02,
          accelY: 0.03,
          accelZ: 9.81,
          ambientNoiseDb: 41.0 + (_rng.nextDouble() * 4),
          networkType: NetworkConnectivityType.wifi,
          screenBrightness: 0.85,
          gpsEnabled: false,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 24.0 + _rng.nextDouble() * 8,
          memoryUsagePercent: 49.0,
          runningBackgroundProcesses: 18,
          isSimulated: true,
          isAtCampus: campusFlag,
        );
      case SimulationPreset.runningWorkout:
        return SensorSnapshot(
          timestamp: DateTime.now(),
          batteryLevel: 47,
          isCharging: false,
          accelX: 3.4 + jitter,
          accelY: 2.9,
          accelZ: 14.2,
          ambientNoiseDb: 74.0 + (_rng.nextDouble() * 8),
          networkType: NetworkConnectivityType.mobile,
          screenBrightness: 0.82,
          gpsEnabled: true,
          activityState: DeviceActivityState.active,
          cpuUsagePercent: 36.0 + _rng.nextDouble() * 7,
          memoryUsagePercent: 56.0,
          runningBackgroundProcesses: 13,
          isSimulated: true,
          isAtCampus: campusFlag,
        );
      case SimulationPreset.autoCycle:
        return _buildSimulatedSnapshot(
          SimulationPreset.meeting,
          campusLocationEnabled: campusLocationEnabled,
          campusLatitude: campusLatitude,
          campusLongitude: campusLongitude,
          simulateAtCampus: simulateAtCampus,
        );
    }
  }

  Future<void> dispose() async {
    await _accelSub?.cancel();
    await _noiseSub?.cancel();
  }
}
