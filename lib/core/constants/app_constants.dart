/// Application-wide constants, sensor thresholds, and configuration defaults.
class AppConstants {
  AppConstants._();

  static const String appName = 'ContextOS';
  static const String appSubtitle = 'Context Adaptive Mobile Computing';
  static const String methodChannelName = 'com.contextos.app/system';

  // Database
  static const String databaseName = 'contextos.db';
  static const int databaseVersion = 3;

  // Context Classification Thresholds
  /// Net linear acceleration delta (m/s^2 above gravity ~9.81)
  static const double stationaryAccelDeltaMax = 0.85;
  static const double walkingAccelDeltaMax = 3.8;

  /// Ambient noise thresholds in dB SPL
  static const double quietNoiseMaxDb = 45.0;
  static const double noisyEnvironmentMinDb = 68.0;

  /// Battery thresholds (%)
  static const int lowBatteryThreshold = 15;
  static const int criticalBatteryThreshold = 10;

  /// College Mode morning window (hours in 24h clock)
  static const int collegeMorningStartHour = 8;
  static const int collegeMorningEndHour = 13;

  /// Default sensor polling interval
  static const int defaultSensorIntervalMs = 2000;
  static const int maxLiveChartSamples = 30;
}
