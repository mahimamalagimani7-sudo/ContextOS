import '../../core/constants/app_constants.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';

/// Shared atomic context extractor used by both Rule-Based and ML classifiers.
class AtomicContextExtractor {
  const AtomicContextExtractor._();

  static Set<AtomicContext> extract(SensorSnapshot s) {
    final atomic = <AtomicContext>{};

    // Motion dimension
    final motion = s.linearMotionDelta;
    if (motion <= AppConstants.stationaryAccelDeltaMax) {
      atomic.add(AtomicContext.stationary);
    } else if (motion <= AppConstants.walkingAccelDeltaMax) {
      atomic.add(AtomicContext.walking);
    } else {
      atomic.add(AtomicContext.running);
    }

    // Audio dimension
    if (s.ambientNoiseDb <= AppConstants.quietNoiseMaxDb) {
      atomic.add(AtomicContext.quietEnvironment);
    } else if (s.ambientNoiseDb >= AppConstants.noisyEnvironmentMinDb) {
      atomic.add(AtomicContext.noisyEnvironment);
    }

    // Power dimension
    if (s.isCharging) {
      atomic.add(AtomicContext.charging);
    } else if (s.batteryLevel < AppConstants.lowBatteryThreshold) {
      atomic.add(AtomicContext.lowBattery);
    }

    // Network dimension
    switch (s.networkType) {
      case NetworkConnectivityType.wifi:
        atomic.add(AtomicContext.connectedToWifi);
        break;
      case NetworkConnectivityType.mobile:
        atomic.add(AtomicContext.mobileDataMode);
        break;
      case NetworkConnectivityType.offline:
        atomic.add(AtomicContext.offlineMode);
        break;
    }

    // Location dimension
    if (s.gpsEnabled) {
      atomic.add(AtomicContext.gpsActive);
    }
    if (s.isAtCampus) {
      atomic.add(AtomicContext.atCampus);
    }

    return atomic;
  }
}
