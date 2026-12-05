import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/analytics_summary.dart';

/// Displays the daily Sustainability Green Score (0-100), component metrics,
/// efficiency breakdown chart, daily trend graph, and weekly comparison.
class SustainabilityScoreCard extends StatelessWidget {
  const SustainabilityScoreCard({
    super.key,
    required this.sustainability,
    required this.comparison,
    this.compact = false,
  });

  final SustainabilityMetrics sustainability;
  final PerformanceComparison comparison;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final score = sustainability.greenScore;
    final scoreColor = score >= 75
        ? AppTheme.success
        : (score >= 50 ? AppTheme.info : AppTheme.warning);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.eco_rounded, color: scoreColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SUSTAINABILITY SCORE',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.0,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scoreColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    sustainability.ratingLabel,
                    style: TextStyle(
                      color: scoreColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                SizedBox(
                  width: 86,
                  height: 86,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 86,
                        height: 86,
                        child: CircularProgressIndicator(
                          value: (score / 100).clamp(0.0, 1.0),
                          strokeWidth: 9,
                          color: scoreColor,
                          backgroundColor: scheme.surfaceContainerHighest,
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$score',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: scoreColor,
                                ),
                          ),
                          Text(
                            'Green Score',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      _EfficiencyMeterRow(
                        label: 'Battery Saved',
                        percentText:
                            '+${comparison.batteryDrainReductionPct.toStringAsFixed(0)}%',
                        score: sustainability.batterySavedScore,
                        color: AppTheme.success,
                      ),
                      const SizedBox(height: 8),
                      _EfficiencyMeterRow(
                        label: 'CPU Reduction',
                        percentText:
                            '-${comparison.cpuReductionPct.toStringAsFixed(0)}%',
                        score: sustainability.cpuReductionScore,
                        color: AppTheme.info,
                      ),
                      const SizedBox(height: 8),
                      _EfficiencyMeterRow(
                        label: 'BG Process Cut',
                        percentText:
                            '-${comparison.bgActivityReductionPct.toStringAsFixed(0)}%',
                        score: sustainability.bgProcessReductionScore,
                        color: Colors.teal,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 18),
              Text(
                'Efficiency Breakdown (0-100)',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 140,
                child: BarChart(
                  BarChartData(
                    maxY: 100,
                    alignment: BarChartAlignment.spaceAround,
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
                          reservedSize: 28,
                          getTitlesWidget: (v, _) => Text(
                            '${v.toInt()}',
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
                            const labels = ['Battery', 'CPU', 'BG Tasks', 'Green'];
                            final idx = value.toInt();
                            if (idx < 0 || idx >= labels.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 5),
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
                    barGroups: [
                      _singleBar(0, sustainability.batterySavedScore, AppTheme.success),
                      _singleBar(1, sustainability.cpuReductionScore, AppTheme.info),
                      _singleBar(2, sustainability.bgProcessReductionScore, Colors.teal),
                      _singleBar(3, score.toDouble(), scoreColor),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Daily Green Score Trend',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 155,
                child: LineChart(
                  LineChartData(
                    minY: 20,
                    maxY: 105,
                    borderData: FlBorderData(show: false),
                    gridData: FlGridData(
                      show: true,
                      horizontalInterval: 20,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (v) => FlLine(
                        color: scheme.outlineVariant.withOpacity(0.3),
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: _buildTimeAxisTitles(
                      context,
                      sustainability.dailyTrend,
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < sustainability.dailyTrend.length; i++)
                            FlSpot(
                              i.toDouble(),
                              sustainability.dailyTrend[i].normalValue,
                            ),
                        ],
                        isCurved: true,
                        color: scheme.outline,
                        dashArray: [5, 4],
                        barWidth: 2,
                        dotData: const FlDotData(show: false),
                      ),
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < sustainability.dailyTrend.length; i++)
                            FlSpot(
                              i.toDouble(),
                              sustainability.dailyTrend[i].contextOsValue,
                            ),
                        ],
                        isCurved: true,
                        color: AppTheme.success,
                        barWidth: 3,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: AppTheme.success.withOpacity(0.14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Weekly Efficiency Comparison (Normal vs ContextOS)',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 165,
                child: BarChart(
                  BarChartData(
                    maxY: 105,
                    alignment: BarChartAlignment.spaceAround,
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
                    titlesData: _buildTimeAxisTitles(
                      context,
                      sustainability.weeklyComparison,
                    ),
                    barGroups: [
                      for (var i = 0; i < sustainability.weeklyComparison.length; i++)
                        BarChartGroupData(
                          x: i,
                          barsSpace: 4,
                          barRods: [
                            BarChartRodData(
                              toY: sustainability.weeklyComparison[i].normalValue
                                  .clamp(0, 100),
                              width: 10,
                              color: scheme.outline.withOpacity(0.55),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                            BarChartRodData(
                              toY: sustainability.weeklyComparison[i].contextOsValue
                                  .clamp(0, 100),
                              width: 10,
                              color: AppTheme.success,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  BarChartGroupData _singleBar(int x, double val, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: val.clamp(0, 100),
          width: 22,
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ],
    );
  }

  FlTitlesData _buildTimeAxisTitles(
    BuildContext context,
    List<MetricTimePoint> points,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: 25,
          reservedSize: 28,
          getTitlesWidget: (v, _) => Text(
            '${v.toInt()}',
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
            if (idx < 0 || idx >= points.length) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                points[idx].label,
                style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EfficiencyMeterRow extends StatelessWidget {
  const _EfficiencyMeterRow({
    required this.label,
    required this.percentText,
    required this.score,
    required this.color,
  });

  final String label;
  final String percentText;
  final double score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            Text(
              percentText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (score / 100).clamp(0.0, 1.0),
            minHeight: 5.5,
            color: color,
          ),
        ),
      ],
    );
  }
}
