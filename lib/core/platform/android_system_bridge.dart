import 'package:flutter/services.dart';
import '../constants/app_constants.dart';

/// Native telemetry snapshot returned by Android MethodChannel.
class NativeDeviceTelemetry {
  const NativeDeviceTelemetry({
    required this.isInteractive,
    required this.isPowerSaveMode,
    required this.isDndPolicyGranted,
    required this.ringerMode,
    required this.memoryUsagePercent,
    required this.availableMemoryMb,
    required this.runningProcesses,
    required this.cpuUsagePercent,
    this.isNativeConnected = false,
    this.batteryLevel,
    this.isCharging,
  });

  final bool isInteractive;
  final bool isPowerSaveMode;
  final bool isDndPolicyGranted;
  final String ringerMode;
  final double memoryUsagePercent;
  final double availableMemoryMb;
  final int runningProcesses;
  final double cpuUsagePercent;
  final bool isNativeConnected;
  final int? batteryLevel;
  final bool? isCharging;

  factory NativeDeviceTelemetry.fallback() => const NativeDeviceTelemetry(
        isInteractive: true,
        isPowerSaveMode: false,
        isDndPolicyGranted: false,
        ringerMode: 'normal',
        memoryUsagePercent: 48.0,
        availableMemoryMb: 2400.0,
        runningProcesses: 14,
        cpuUsagePercent: 21.0,
        isNativeConnected: false,
      );

  factory NativeDeviceTelemetry.fromMap(Map<dynamic, dynamic> map) {
    final rawBatt = (map['batteryLevel'] as num?)?.toInt();
    return NativeDeviceTelemetry(
      isInteractive: map['isInteractive'] as bool? ?? true,
      isPowerSaveMode: map['isPowerSaveMode'] as bool? ?? false,
      isDndPolicyGranted: map['isDndPolicyGranted'] as bool? ?? false,
      ringerMode: map['ringerMode'] as String? ?? 'normal',
      memoryUsagePercent: (map['memoryUsagePercent'] as num?)?.toDouble() ?? 48.0,
      availableMemoryMb: (map['availableMemoryMb'] as num?)?.toDouble() ?? 2400.0,
      runningProcesses: (map['runningProcesses'] as num?)?.toInt() ?? 14,
      cpuUsagePercent: (map['cpuUsagePercent'] as num?)?.toDouble() ?? 21.0,
      isNativeConnected: true,
      batteryLevel: (rawBatt != null && rawBatt >= 0 && rawBatt <= 100) ? rawBatt : null,
      isCharging: map['isCharging'] as bool?,
    );
  }
}

/// Bridge to native Android system services via MethodChannel.
class AndroidSystemBridge {
  AndroidSystemBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(AppConstants.methodChannelName);

  final MethodChannel _channel;

  Future<NativeDeviceTelemetry> getDeviceMetrics() async {
    try {
      final result = await _channel.invokeMapMethod<dynamic, dynamic>('getDeviceMetrics');
      if (result == null) return NativeDeviceTelemetry.fallback();
      return NativeDeviceTelemetry.fromMap(result);
    } on PlatformException {
      return NativeDeviceTelemetry.fallback();
    } on MissingPluginException {
      return NativeDeviceTelemetry.fallback();
    }
  }

  /// Sets Android ringer mode ('normal', 'vibrate', 'silent') when DND permission is granted.
  Future<bool> setRingerMode(String mode) async {
    try {
      final applied = await _channel.invokeMethod<bool>(
        'setRingerMode',
        {'mode': mode},
      );
      return applied ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openNotificationPolicySettings() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openNotificationPolicySettings');
      return opened ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
