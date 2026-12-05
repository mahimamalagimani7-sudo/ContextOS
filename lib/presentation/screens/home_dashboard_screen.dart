import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../viewmodels/settings_viewmodel.dart';
import '../widgets/ai_prediction_card.dart';
import '../widgets/ai_recommendation_panel.dart';
import '../widgets/campus_location_dialog.dart';
import '../widgets/college_mode_card.dart';
import '../widgets/context_badge.dart';
import '../widgets/context_os_assistant_card.dart';
import '../widgets/emergency_battery_card.dart';
import '../widgets/metric_tile.dart';
import '../widgets/sustainability_score_card.dart';

/// 2. Executive Dashboard: modern hackathon-ready command center unifying
/// live context, AI prediction & policy preloading, emergency battery guardian,
/// sustainability Green Score, telemetry, and AI Recommendation Panel.
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({
    super.key,
    this.onOpenVoiceControl,
  });

  final VoidCallback? onOpenVoiceControl;

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  final GlobalKey _recommendationsKey = GlobalKey();
  int _lastHandledFocusTick = 0;

  void _scrollToRecommendations() {
    final ctx = _recommendationsKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final osState = ref.watch(contextOsViewModelProvider);
    final settings = ref.watch(settingsViewModelProvider);
    final snapshot = osState.currentSnapshot;
    final evaluation = osState.currentEvaluation;
    final policyExec = osState.activePolicyExecution;
    final analytics = osState.analyticsSummary;

    if (osState.recommendationsFocusTick != _lastHandledFocusTick) {
      _lastHandledFocusTick = osState.recommendationsFocusTick;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToRecommendations();
      });
    }

    if (snapshot == null || evaluation == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final scheme = Theme.of(context).colorScheme;
    final greenScore = analytics?.sustainability.greenScore ?? 0;

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(contextOsViewModelProvider.notifier).refreshCycle(forceLog: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: [
          // Executive Hero Banner
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primaryContainer.withOpacity(0.75),
                  scheme.secondaryContainer.withOpacity(0.45),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.primary.withOpacity(0.22)),
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'EXECUTIVE CONTEXT COMMAND',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                    ),
                    const Spacer(),
                    Chip(
                      avatar: Icon(
                        snapshot.isSimulated
                            ? Icons.science_outlined
                            : Icons.sensors,
                        size: 15,
                      ),
                      label: Text(
                        snapshot.isSimulated ? 'Simulated' : 'Live Sensors',
                        style: const TextStyle(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ContextModeBadge(
                  mode: evaluation.compositeMode,
                  confidence: evaluation.confidence,
                ),
                const SizedBox(height: 8),
                Text(
                  evaluation.compositeMode.description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: evaluation.atomicContexts
                      .map(
                        (a) => Chip(
                          label: Text(a.label),
                          labelStyle: const TextStyle(fontSize: 11),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _HeroMiniStat(
                      icon: Icons.eco_rounded,
                      label: 'Green Score',
                      value: analytics == null ? '--' : '$greenScore/100',
                      color: AppTheme.success,
                    ),
                    const SizedBox(width: 8),
                    _HeroMiniStat(
                      icon: Icons.battery_saver_rounded,
                      label: 'Battery Saved',
                      value: analytics == null
                          ? '--'
                          : Formatters.percent(
                              analytics.batterySavingsPercent,
                              decimals: 0,
                            ),
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    if (widget.onOpenVoiceControl != null)
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: widget.onOpenVoiceControl,
                          icon: const Icon(Icons.mic_rounded, size: 17),
                          label: const Text(
                            'Voice',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Emergency Battery Guardian (< 10%)
          if (osState.emergencyPlan != null) ...[
            EmergencyBatteryGuardianCard(
              plan: osState.emergencyPlan!,
              onActivatePlan: () => ref
                  .read(contextOsViewModelProvider.notifier)
                  .activateEmergencyPlan(),
            ),
            const SizedBox(height: 12),
          ],

          // ContextOS Assistant Copilot Card
          if (osState.assistantInsight != null) ...[
            ContextOsAssistantCard(
              insight: osState.assistantInsight!,
              onApplyAction: () => ref
                  .read(contextOsViewModelProvider.notifier)
                  .applyAssistantRecommendation(),
              onOpenVoice: widget.onOpenVoiceControl,
            ),
            const SizedBox(height: 12),
          ],

          // AI Context Prediction & Smart Policy Preloading
          if (settings.aiPredictionEnabled &&
              osState.currentPrediction != null) ...[
            AiPredictionCard(
              prediction: osState.currentPrediction!,
              currentMode: evaluation.compositeMode,
              autoApplyPredictedPolicy: settings.autoApplyPredictedPolicy,
              onToggleAutoApply: (val) => ref
                  .read(settingsViewModelProvider.notifier)
                  .setAutoApplyPredictedPolicy(val),
              isDemoActive: osState.isDemoRoutineActive,
              onActivatePreloaded: () => ref
                  .read(contextOsViewModelProvider.notifier)
                  .activatePreloadedPolicy(),
              onToggleDemoRoutine: (enabled) => ref
                  .read(contextOsViewModelProvider.notifier)
                  .toggleDemoRoutine(enabled),
            ),
            const SizedBox(height: 12),
          ],

          // Compact Sustainability Score Card
          if (analytics != null) ...[
            SustainabilityScoreCard(
              sustainability: analytics.sustainability,
              comparison: analytics.comparison,
              compact: true,
            ),
            const SizedBox(height: 12),
          ],

          // Student / College Mode Card
          CollegeModeCard(
            snapshot: snapshot,
            evaluation: evaluation,
            settings: settings,
            onToggleSimulateCampus: (val) => ref
                .read(settingsViewModelProvider.notifier)
                .setSimulateAtCampus(val),
            onActivateCollegeMode: () => ref
                .read(settingsViewModelProvider.notifier)
                .setManualOverride(
                  enabled: true,
                  mode: CompositeContextMode.collegeMode,
                ),
            onConfigureCampusLocation: () => showCampusLocationDialog(
              context,
              ref.read(settingsViewModelProvider.notifier),
              settings,
            ),
          ),
          const SizedBox(height: 12),

          // Manual Override Switch Card
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.pan_tool_alt_rounded,
                      color: settings.manualOverrideEnabled
                          ? AppTheme.warning
                          : scheme.onSurfaceVariant,
                    ),
                    title: const Text(
                      'Manual Override',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      settings.manualOverrideEnabled
                          ? 'Auto-detection paused; forcing selected profile'
                          : 'ContextOS dynamically adapts policies automatically',
                    ),
                    value: settings.manualOverrideEnabled,
                    onChanged: (val) => ref
                        .read(settingsViewModelProvider.notifier)
                        .setManualOverride(enabled: val),
                  ),
                  if (settings.manualOverrideEnabled) ...[
                    const Divider(height: 12),
                    DropdownButtonFormField<CompositeContextMode>(
                      value: settings.manualOverrideMode ??
                          CompositeContextMode.meeting,
                      decoration: const InputDecoration(
                        labelText: 'Forced Context Mode',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: CompositeContextMode.values
                          .where((m) => m != CompositeContextMode.manualOverride)
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(m.title),
                            ),
                          )
                          .toList(),
                      onChanged: (mode) {
                        if (mode != null) {
                          ref
                              .read(settingsViewModelProvider.notifier)
                              .setManualOverride(enabled: true, mode: mode);
                        }
                      },
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Active Policy Card
          if (policyExec != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_outlined, color: scheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Active Policy: ${policyExec.policy.name}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      policyExec.policy.description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: policyExec.policy.actionSummary
                          .map(
                            (action) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withOpacity(0.6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                action,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Live Telemetry & Battery',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                'Updated ${Formatters.timeOnly(snapshot.timestamp)}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
          if (!snapshot.isSimulated &&
              (!osState.isMicGranted || !osState.isLocationGranted)) ...[
            const SizedBox(height: 8),
            Card(
              color: AppTheme.info.withOpacity(0.10),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.sensors_rounded, color: AppTheme.info),
                title: const Text(
                  'Mic or GPS permission needed for full live telemetry',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                trailing: TextButton(
                  onPressed: () => ref
                      .read(contextOsViewModelProvider.notifier)
                      .requestPermissions(),
                  child: const Text('Grant'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.65,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              MetricTile(
                icon: snapshot.isCharging
                    ? Icons.battery_charging_full_rounded
                    : Icons.battery_std_rounded,
                label: 'Battery Status',
                value: '${snapshot.batteryLevel}%',
                subtitle: snapshot.isCharging
                    ? 'Charging'
                    : (snapshot.batteryLevel < 10
                        ? 'Critical (<10%)'
                        : (snapshot.batteryLevel < 15
                            ? 'Low Battery'
                            : 'Discharging')),
                accentColor: snapshot.isCharging
                    ? AppTheme.success
                    : (snapshot.batteryLevel < 15
                        ? AppTheme.danger
                        : scheme.primary),
              ),
              MetricTile(
                icon: Icons.directions_run_rounded,
                label: 'Motion Delta',
                value: Formatters.acceleration(snapshot.linearMotionDelta),
                subtitle: snapshot.linearMotionDelta < 0.85
                    ? 'Stationary'
                    : (snapshot.linearMotionDelta < 3.8
                        ? 'Walking'
                        : 'Running'),
              ),
              MetricTile(
                icon: Icons.graphic_eq_rounded,
                label: 'Ambient Noise',
                value: Formatters.decibels(snapshot.ambientNoiseDb),
                subtitle: snapshot.ambientNoiseDb <= 45
                    ? 'Quiet'
                    : (snapshot.ambientNoiseDb >= 68 ? 'Noisy' : 'Moderate'),
                accentColor: snapshot.ambientNoiseDb >= 68
                    ? AppTheme.warning
                    : AppTheme.info,
              ),
              MetricTile(
                icon: snapshot.networkType == NetworkConnectivityType.wifi
                    ? Icons.wifi_rounded
                    : (snapshot.networkType == NetworkConnectivityType.mobile
                        ? Icons.signal_cellular_alt_rounded
                        : Icons.wifi_off_rounded),
                label: 'Network & Campus',
                value: snapshot.networkType == NetworkConnectivityType.wifi
                    ? 'WiFi'
                    : (snapshot.networkType == NetworkConnectivityType.mobile
                        ? 'Mobile Data'
                        : 'Offline'),
                subtitle: snapshot.isAtCampus
                    ? 'At Campus • ${snapshot.gpsEnabled ? 'GPS On' : 'GPS Off'}'
                    : (snapshot.gpsEnabled ? 'GPS Active' : 'GPS Off'),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // AI Recommendation Panel
          Container(
            key: _recommendationsKey,
            child: AiRecommendationPanel(
              recommendations: osState.visibleRecommendations,
              onApply: (rec) => ref
                  .read(contextOsViewModelProvider.notifier)
                  .applyRecommendation(rec),
              onDismiss: (id) => ref
                  .read(contextOsViewModelProvider.notifier)
                  .dismissRecommendation(id),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withOpacity(0.75),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
