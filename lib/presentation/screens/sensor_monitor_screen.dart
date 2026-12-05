import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/app_settings.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../viewmodels/settings_viewmodel.dart';
import '../widgets/realtime_sensor_chart.dart';

/// 3. Sensor Monitor Screen: real-time multi-sensor inspection, charts,
/// hardware permissions, and simulation scenario testing.
class SensorMonitorScreen extends ConsumerWidget {
  const SensorMonitorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final osState = ref.watch(contextOsViewModelProvider);
    final settings = ref.watch(settingsViewModelProvider);
    final snapshot = osState.currentSnapshot;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Simulation & Sensor Source Controls
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Sensor Simulation Mode',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Inject synthetic scenarios to test context transitions without hardware motion',
                  ),
                  value: settings.simulationMode,
                  onChanged: (v) => ref
                      .read(settingsViewModelProvider.notifier)
                      .setSimulationMode(v),
                ),
                if (settings.simulationMode) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<SimulationPreset>(
                    value: settings.simulationPreset,
                    decoration: const InputDecoration(
                      labelText: 'Simulation Scenario',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: SimulationPreset.values
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.label),
                          ),
                        )
                        .toList(),
                    onChanged: (preset) {
                      if (preset != null) {
                        ref
                            .read(settingsViewModelProvider.notifier)
                            .setSimulationPreset(preset);
                      }
                    },
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _ChannelHealthChip(
                        label: 'Accel',
                        active: osState.isAccelLive,
                      ),
                      _ChannelHealthChip(
                        label: osState.isMicGranted ? 'Mic Audio' : 'Mic Perm Needed',
                        active: osState.isNoiseLive || osState.isMicGranted,
                      ),
                      _ChannelHealthChip(
                        label: osState.isLocationGranted ? 'GPS Ready' : 'GPS Perm Needed',
                        active: osState.isLocationGranted,
                      ),
                      _ChannelHealthChip(
                        label: 'Android Bridge',
                        active: osState.isNativeBridgeConnected,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => ref
                            .read(contextOsViewModelProvider.notifier)
                            .refreshCycle(forceLog: true),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Sample Now'),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () => ref
                            .read(contextOsViewModelProvider.notifier)
                            .requestPermissions(),
                        icon: const Icon(Icons.perm_device_information_rounded, size: 18),
                        label: const Text('Enable Live Sensors'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Real-Time Chart
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Real-Time Sensor Waveform',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Streaming last ${osState.recentSnapshots.length} samples',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                RealtimeSensorChart(snapshots: osState.recentSnapshots),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),
        Text(
          'All 7 Multi-Sensor Channels',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),

        if (snapshot != null) ...[
          _SensorDetailTile(
            icon: Icons.battery_charging_full_rounded,
            title: '1. Battery & Charging State',
            value:
                '${snapshot.batteryLevel}% (${snapshot.isCharging ? 'Charging' : 'On Battery'})',
            detail: snapshot.batteryLevel < 15
                ? 'Below 15% low-battery trigger threshold'
                : 'Normal reserve',
            accent: snapshot.batteryLevel < 15
                ? AppTheme.danger
                : AppTheme.success,
          ),
          _SensorDetailTile(
            icon: Icons.speed_rounded,
            title: '2. 3-Axis Accelerometer',
            value:
                '|a| = ${Formatters.acceleration(snapshot.accelMagnitude)} (Δ ${snapshot.linearMotionDelta.toStringAsFixed(2)})',
            detail:
                'X: ${snapshot.accelX.toStringAsFixed(2)}  Y: ${snapshot.accelY.toStringAsFixed(2)}  Z: ${snapshot.accelZ.toStringAsFixed(2)}',
            accent: scheme.primary,
          ),
          _SensorDetailTile(
            icon: Icons.mic_rounded,
            title: '3. Microphone Ambient Noise',
            value: Formatters.decibels(snapshot.ambientNoiseDb),
            detail: snapshot.ambientNoiseDb <= 45
                ? 'Quiet environment (<= 45 dB)'
                : (snapshot.ambientNoiseDb >= 68
                    ? 'Noisy environment (>= 68 dB)'
                    : 'Moderate ambient level'),
            accent: AppTheme.warning,
          ),
          _SensorDetailTile(
            icon: Icons.wifi_tethering_rounded,
            title: '4. Network Connectivity',
            value: snapshot.networkType.label,
            detail: 'Monitors WiFi vs cellular energy profile',
            accent: AppTheme.info,
          ),
          _SensorDetailTile(
            icon: Icons.brightness_6_rounded,
            title: '5. Screen Brightness',
            value: Formatters.percent(snapshot.screenBrightness * 100),
            detail: 'Dynamically dimmed by battery/meeting policies',
            accent: scheme.tertiary,
          ),
          _SensorDetailTile(
            icon: Icons.location_on_rounded,
            title: '6. Location Status (GPS)',
            value: snapshot.gpsEnabled ? 'GPS Enabled' : 'GPS Disabled',
            detail: 'Throttled when stationary to prevent radio drain',
            accent: snapshot.gpsEnabled ? AppTheme.success : scheme.outline,
          ),
          _SensorDetailTile(
            icon: Icons.devices_other_rounded,
            title: '7. Device Activity State',
            value: snapshot.activityState.label,
            detail:
                'CPU: ${snapshot.cpuUsagePercent.toStringAsFixed(1)}% • RAM: ${snapshot.memoryUsagePercent.toStringAsFixed(1)}% • BG Procs: ${snapshot.runningBackgroundProcesses}',
            accent: scheme.secondary,
          ),
        ],
      ],
    );
  }
}

class _SensorDetailTile extends StatelessWidget {
  const _SensorDetailTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String value;
  final String detail;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: accent.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text('$value\n$detail'),
        isThreeLine: true,
      ),
    );
  }
}

class _ChannelHealthChip extends StatelessWidget {
  const _ChannelHealthChip({
    required this.label,
    required this.active,
  });

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? AppTheme.success : AppTheme.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
