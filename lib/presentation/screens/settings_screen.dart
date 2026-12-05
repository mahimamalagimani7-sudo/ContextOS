import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/detected_context.dart';
import '../providers/di_providers.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../viewmodels/settings_viewmodel.dart';
import '../widgets/campus_location_dialog.dart';
import 'auth_screen.dart';

/// 7. Settings Screen: Dark mode, ML vs Rule engine, sampling interval,
/// simulation mode, Android DND permissions, Firebase sync, and local SQLite reset.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsViewModelProvider);
    final settingsVm = ref.read(settingsViewModelProvider.notifier);
    final authState = ref.watch(authViewModelProvider);
    final authVm = ref.read(authViewModelProvider.notifier);
    final firebaseSync = ref.watch(firebaseSyncServiceProvider);
    final systemBridge = ref.read(androidSystemBridgeProvider);
    final user = authState.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionHeader('Account'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      user?.initials ?? 'G',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  title: Text(user?.displayName ?? 'Not Signed In'),
                  subtitle: Text(
                    user == null
                        ? 'Sign in or create an account to sync preferences'
                        : user.isGuest
                            ? 'Guest Session (${user.isFirebaseBacked ? 'Firebase Anonymous' : 'Local'})'
                            : '${user.email} • ${user.isFirebaseBacked ? 'Firebase Auth' : 'Local Account'}',
                  ),
                ),
                const Divider(height: 1),
                if (user == null || user.isGuest)
                  ListTile(
                    leading: const Icon(Icons.login_rounded),
                    title: const Text('Log In or Sign Up'),
                    subtitle: const Text(
                      'Switch to a personal account',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AuthScreen(),
                        ),
                      );
                    },
                  )
                else
                  ListTile(
                    leading: Icon(
                      Icons.logout_rounded,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: Text(
                      'Sign Out',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      await authVm.signOut();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const AuthScreen(),
                        ),
                        (_) => false,
                      );
                    },
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          _SectionHeader('Appearance'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Theme Mode',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (sel) =>
                        settingsVm.setThemeMode(sel.first),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),
          _SectionHeader('Adaptive Intelligence'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Use ML Classifier (Naive Bayes)'),
                  subtitle: const Text(
                    'Off: deterministic rules • On: probabilistic Gaussian feature scoring',
                  ),
                  value: settings.engineType == ClassificationEngineType.mlLite,
                  onChanged: (useMl) => settingsVm.setEngineType(
                    useMl
                        ? ClassificationEngineType.mlLite
                        : ClassificationEngineType.ruleBased,
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Auto-Apply Dynamic Policies'),
                  subtitle: const Text(
                    'Automatically adjust brightness, polling, and ringer on context change',
                  ),
                  value: settings.autoApplyPolicies,
                  onChanged: settingsVm.setAutoApplyPolicies,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('AI Next-Context Prediction'),
                  subtitle: const Text(
                    'Predict upcoming contexts from historical behavior using on-device ML',
                  ),
                  value: settings.aiPredictionEnabled,
                  onChanged: settingsVm.setAiPredictionEnabled,
                ),
                if (settings.aiPredictionEnabled) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Auto-Preload Optimal Policy'),
                    subtitle: const Text(
                      'Stage predicted policy in standby before movement or transition starts',
                    ),
                    value: settings.autoPreloadPredictedPolicy,
                    onChanged: settingsVm.setAutoPreloadPredictedPolicy,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Auto-Apply Preloaded Policy'),
                    subtitle: const Text(
                      'Off: wait for manual approval • On: enforce automatically at confidence threshold',
                    ),
                    value: settings.autoApplyPredictedPolicy,
                    onChanged: settingsVm.setAutoApplyPredictedPolicy,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Preload Confidence Threshold'),
                    subtitle: Text(
                      'Minimum confidence: ${(settings.predictionConfidenceThreshold * 100).round()}%',
                    ),
                    trailing: DropdownButton<double>(
                      value: const [0.50, 0.60, 0.75].contains(
                        settings.predictionConfidenceThreshold,
                      )
                          ? settings.predictionConfidenceThreshold
                          : 0.60,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 0.50, child: Text('50%')),
                        DropdownMenuItem(value: 0.60, child: Text('60%')),
                        DropdownMenuItem(value: 0.75, child: Text('75%')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          settingsVm.setPredictionConfidenceThreshold(val);
                        }
                      },
                    ),
                  ),
                ],
                const Divider(height: 1),
                ListTile(
                  title: const Text('Base Sensor Sampling Interval'),
                  subtitle: Text(
                    '${(settings.samplingIntervalMs / 1000).toStringAsFixed(1)} seconds',
                  ),
                  trailing: DropdownButton<int>(
                    value: settings.samplingIntervalMs,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 1000, child: Text('1.0s')),
                      DropdownMenuItem(value: 2000, child: Text('2.0s')),
                      DropdownMenuItem(value: 3000, child: Text('3.0s')),
                      DropdownMenuItem(value: 5000, child: Text('5.0s')),
                    ],
                    onChanged: (val) {
                      if (val != null) settingsVm.setSamplingInterval(val);
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const _SectionHeader('Student / College Mode Campus Location'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Enable Campus Geofencing'),
                  subtitle: Text(
                    '${settings.campusName} (${settings.campusRadiusMeters.round()}m radius)',
                  ),
                  value: settings.campusLocationEnabled,
                  onChanged: settingsVm.setCampusLocationEnabled,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Simulate At Campus Location'),
                  subtitle: const Text(
                    'Treat current location as inside campus for weekday morning College Mode testing',
                  ),
                  value: settings.simulateAtCampus,
                  onChanged: settingsVm.setSimulateAtCampus,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.school_outlined),
                  title: const Text('Configure Campus Coordinates'),
                  subtitle: Text(
                    'Lat ${settings.campusLatitude.toStringAsFixed(4)}, Lng ${settings.campusLongitude.toStringAsFixed(4)}',
                  ),
                  trailing: const Icon(Icons.edit_location_alt_outlined),
                  onTap: () => showCampusLocationDialog(context, settingsVm, settings),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          _SectionHeader('Sensors & Android System Access'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Simulation Mode'),
                  subtitle: Text(
                    settings.simulationMode
                        ? settings.simulationPreset.label
                        : 'Using live device hardware sensors',
                  ),
                  value: settings.simulationMode,
                  onChanged: settingsVm.setSimulationMode,
                ),
                if (settings.simulationMode) ...[
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Simulated Scenario'),
                    trailing: DropdownButton<SimulationPreset>(
                      value: settings.simulationPreset,
                      underline: const SizedBox.shrink(),
                      items: SimulationPreset.values
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(
                                p.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (p) {
                        if (p != null) settingsVm.setSimulationPreset(p);
                      },
                    ),
                  ),
                ],
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_off_outlined),
                  title: const Text('Do Not Disturb Policy Access'),
                  subtitle: const Text(
                    'Required on Android for Meeting Mode silent/vibrate control',
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => systemBridge.openNotificationPolicySettings(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          _SectionHeader('Cloud Sync & Local SQLite Storage'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Firebase Cloud Sync'),
                  subtitle: Text('Status: ${firebaseSync.statusLabel}'),
                  value: settings.firebaseSyncEnabled,
                  onChanged: settingsVm.setFirebaseSync,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('Clear SQLite Context & Sensor Logs'),
                  subtitle: const Text('Resets local transition history'),
                  onTap: () async {
                    await ref
                        .read(contextOsViewModelProvider.notifier)
                        .clearAllLogs();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Local SQLite telemetry logs cleared.'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.0,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}
