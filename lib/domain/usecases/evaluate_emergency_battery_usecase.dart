import '../entities/detected_context.dart';
import '../entities/emergency_battery_plan.dart';
import '../entities/sensor_snapshot.dart';

/// Generates an Emergency Battery Guardian optimization plan when battery < 10%.
class EvaluateEmergencyBatteryUseCase {
  const EvaluateEmergencyBatteryUseCase();

  EmergencyBatteryPlan? call(SensorSnapshot snapshot) {
    if (snapshot.isCharging || snapshot.batteryLevel >= 10) {
      return null;
    }

    final battery = snapshot.batteryLevel.clamp(1, 9);
    // Estimate current drain rate (%/hr) from brightness, GPS, CPU, and network.
    var drainPerHour = 14.0;
    if (snapshot.screenBrightness > 0.6) drainPerHour += 4.5;
    if (snapshot.gpsEnabled) drainPerHour += 3.5;
    if (snapshot.networkType == NetworkConnectivityType.mobile) {
      drainPerHour += 3.0;
    }
    if (snapshot.cpuUsagePercent > 28) drainPerHour += 2.5;

    final baselineMinutes = ((battery / drainPerHour) * 60).round().clamp(6, 75);

    // Optimized drain rate after emergency throttling (~38-48% reduction).
    final optimizedDrainPerHour = (drainPerHour * 0.56).clamp(6.0, 14.0);
    final optimizedMinutes =
        ((battery / optimizedDrainPerHour) * 60).round().clamp(baselineMinutes + 8, 130);
    final gainMinutes = optimizedMinutes - baselineMinutes;
    final gainPercent = ((gainMinutes / baselineMinutes) * 100).clamp(25.0, 85.0);

    final actions = <String>[
      if (snapshot.screenBrightness > 0.25)
        'Dim screen brightness from ${(snapshot.screenBrightness * 100).round()}% to 18%',
      'Disable background network sync & push polling',
      if (snapshot.gpsEnabled) 'Switch GPS radio to Low Power / standby',
      'Throttle CPU governor & pause ${snapshot.runningBackgroundProcesses} background tasks',
      'Set ringer to Vibrate / Silent to avoid wake-screen alerts',
    ];

    final targetMode = snapshot.linearMotionDelta > 0.85
        ? CompositeContextMode.energySavingTravel
        : CompositeContextMode.lowBatterySaver;

    return EmergencyBatteryPlan(
      currentBatteryPercent: battery,
      estimatedRemainingMinutes: baselineMinutes,
      optimizedRemainingMinutes: optimizedMinutes,
      expectedGainMinutes: gainMinutes,
      expectedGainPercent: gainPercent,
      recommendedActions: actions,
      targetMode: targetMode,
      isCritical: true,
    );
  }
}
