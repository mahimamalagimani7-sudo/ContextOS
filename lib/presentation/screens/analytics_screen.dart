import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../widgets/comparison_bar_chart.dart';
import '../widgets/context_badge.dart';
import '../widgets/metric_tile.dart';
import '../widgets/sustainability_score_card.dart';

/// 6. Analytics & Sustainability Screen: Green Score (0-100), efficiency charts,
/// transition frequency, most common context, battery saved per mode,
/// and Normal Mode vs ContextOS Mode benchmarks.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(contextOsViewModelProvider).analyticsSummary;
    final scheme = Theme.of(context).colorScheme;

    if (summary == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final cmp = summary.comparison;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        // Sustainability Green Score (0-100) + Efficiency, Daily Trend & Weekly Comparison
        SustainabilityScoreCard(
          sustainability: summary.sustainability,
          comparison: cmp,
        ),

        const SizedBox(height: 12),

        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.38,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            MetricTile(
              icon: Icons.battery_saver_rounded,
              label: 'Battery Saved',
              value: Formatters.percent(
                summary.batterySavingsPercent,
                decimals: 1,
              ),
              subtitle:
                  '+${summary.estimatedExtraBatteryMinutes} mins extra life',
              accentColor: AppTheme.success,
            ),
            MetricTile(
              icon: Icons.swap_horiz_rounded,
              label: 'Transition Frequency',
              value: '${summary.transitionsPerHour.toStringAsFixed(1)}/hr',
              subtitle: '${summary.contextTransitionCount} total shifts',
              accentColor: scheme.primary,
            ),
            MetricTile(
              icon: summary.mostCommonMode != null
                  ? ContextModeVisuals.iconFor(summary.mostCommonMode!)
                  : Icons.star_outline_rounded,
              label: 'Most Common Context',
              value: summary.mostCommonMode?.title
                      .replaceAll(' Mode', '') ??
                  'Balanced',
              subtitle: summary.mostCommonMode == null
                  ? 'Awaiting logs'
                  : '${summary.mostCommonModeSharePercent.round()}% of sessions',
              accentColor: AppTheme.info,
            ),
            MetricTile(
              icon: Icons.auto_graph_rounded,
              label: 'Resource Impact',
              value: '${summary.resourceOptimizationScore.round()}/100',
              subtitle:
                  '-${cmp.cpuReductionPct.round()}% CPU • -${cmp.bgActivityReductionPct.round()}% BG',
              accentColor: scheme.secondary,
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Battery Saved Per Mode
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Battery Saved per Context Mode',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (summary.batterySavedPerMode.isEmpty)
                  const Text('Log context transitions to see per-mode battery savings.')
                else
                  ...summary.batterySavedPerMode.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            ContextModeVisuals.iconFor(entry.mode),
                            size: 18,
                            color: ContextModeVisuals.colorFor(entry.mode, scheme),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.mode.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '${entry.sampleCount} logged occurrences',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.success.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '+${entry.estimatedBatterySavedPercent.round()}% (+${entry.estimatedExtraMinutes}m)',
                              style: const TextStyle(
                                color: AppTheme.success,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Normal Mode vs ContextOS Mode Performance Comparison
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Resource Optimization Impact (Normal vs ContextOS)',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Measured reduction across battery drain, CPU load, and background tasks',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 14),
                PerformanceComparisonChart(comparison: cmp),
                const SizedBox(height: 14),
                _ComparisonRow(
                  metric: 'Battery Consumption',
                  normal:
                      '${cmp.normalBatteryDrainPctPerHour.toStringAsFixed(1)} %/hr',
                  contextOs:
                      '${cmp.contextOsBatteryDrainPctPerHour.toStringAsFixed(1)} %/hr',
                  delta: '-${cmp.batteryDrainReductionPct.toStringAsFixed(0)}%',
                ),
                const Divider(),
                _ComparisonRow(
                  metric: 'CPU Usage',
                  normal: '${cmp.normalCpuUsagePct.toStringAsFixed(1)}%',
                  contextOs: '${cmp.contextOsCpuUsagePct.toStringAsFixed(1)}%',
                  delta: '-${cmp.cpuReductionPct.toStringAsFixed(0)}%',
                ),
                const Divider(),
                _ComparisonRow(
                  metric: 'Background Activity',
                  normal:
                      '${cmp.normalBgTasksPerMin.toStringAsFixed(1)} tasks/m',
                  contextOs:
                      '${cmp.contextOsBgTasksPerMin.toStringAsFixed(1)} tasks/m',
                  delta: '-${cmp.bgActivityReductionPct.toStringAsFixed(0)}%',
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Battery Discharge Curve
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Projected Daily Battery Endurance',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dashed: Normal Mode • Solid: ContextOS Adaptive Mode',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 14),
                BatteryEnduranceLineChart(series: summary.hourlyBatterySeries),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Context Distribution
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Detected Context Distribution',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (summary.modeDistribution.isEmpty)
                  const Text('No context samples logged yet.')
                else
                  ...summary.modeDistribution.entries.map((entry) {
                    final total = summary.modeDistribution.values
                        .fold<int>(0, (a, b) => a + b);
                    final ratio = total == 0 ? 0.0 : entry.value / total;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                entry.key.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${entry.value} (${(ratio * 100).round()}%)',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: ratio,
                            borderRadius: BorderRadius.circular(6),
                            minHeight: 7,
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.metric,
    required this.normal,
    required this.contextOs,
    required this.delta,
  });

  final String metric;
  final String normal;
  final String contextOs;
  final String delta;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            metric,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            normal,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            contextOs,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppTheme.success.withOpacity(0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            delta,
            style: const TextStyle(
              color: AppTheme.success,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}
