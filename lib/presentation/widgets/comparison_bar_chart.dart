import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/analytics_summary.dart';

/// Grouped bar chart comparing Normal Mode vs ContextOS Mode across
/// Battery Drain, CPU Usage, and Background Process Activity.
class PerformanceComparisonChart extends StatelessWidget {
  const PerformanceComparisonChart({
    super.key,
    required this.comparison,
  });

  final PerformanceComparison comparison;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = [
      _group(
        0,
        comparison.normalBatteryDrainPctPerHour,
        comparison.contextOsBatteryDrainPctPerHour,
        scheme,
      ),
      _group(
        1,
        comparison.normalCpuUsagePct,
        comparison.contextOsCpuUsagePct,
        scheme,
      ),
      _group(
        2,
        comparison.normalBgTasksPerMin,
        comparison.contextOsBgTasksPerMin,
        scheme,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _DotLegend(color: scheme.outline, label: 'Normal Mode'),
            const SizedBox(width: 16),
            const _DotLegend(color: AppTheme.success, label: 'ContextOS Mode'),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: 60,
              gridData: FlGridData(
                show: true,
                horizontalInterval: 15,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (v) => FlLine(
                  color: scheme.outlineVariant.withOpacity(0.3),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    interval: 15,
                    getTitlesWidget: (v, _) => Text(
                      v.toInt().toString(),
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, _) {
                      const labels = ['Batt %/h', 'CPU %', 'BG Tasks/m'];
                      final idx = value.toInt();
                      if (idx < 0 || idx >= labels.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          labels[idx],
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: groups,
            ),
          ),
        ),
      ],
    );
  }

  BarChartGroupData _group(
    int x,
    double normal,
    double contextOs,
    ColorScheme scheme,
  ) {
    return BarChartGroupData(
      x: x,
      barsSpace: 6,
      barRods: [
        BarChartRodData(
          toY: normal.clamp(0, 60),
          width: 16,
          color: scheme.outline.withOpacity(0.65),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
        BarChartRodData(
          toY: contextOs.clamp(0, 60),
          width: 16,
          color: AppTheme.success,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ],
    );
  }
}

/// Battery discharge projection curve comparing Normal Mode vs ContextOS Mode.
class BatteryEnduranceLineChart extends StatelessWidget {
  const BatteryEnduranceLineChart({super.key, required this.series});

  final List<MetricTimePoint> series;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final normalSpots = <FlSpot>[];
    final contextSpots = <FlSpot>[];

    for (var i = 0; i < series.length; i++) {
      normalSpots.add(FlSpot(i.toDouble(), series[i].normalValue));
      contextSpots.add(FlSpot(i.toDouble(), series[i].contextOsValue));
    }

    return SizedBox(
      height: 185,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 105,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            horizontalInterval: 25,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (v) => FlLine(
              color: scheme.outlineVariant.withOpacity(0.3),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 25,
                reservedSize: 34,
                getTitlesWidget: (v, _) => Text(
                  '${v.toInt()}%',
                  style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                getTitlesWidget: (value, _) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= series.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      series[idx].label,
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: normalSpots,
              isCurved: true,
              color: scheme.outline,
              dashArray: [6, 4],
              barWidth: 2.5,
              dotData: const FlDotData(show: false),
            ),
            LineChartBarData(
              spots: contextSpots,
              isCurved: true,
              color: scheme.primary,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: scheme.primary.withOpacity(0.12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DotLegend extends StatelessWidget {
  const _DotLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
