import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/sensor_snapshot.dart';

/// Real-time dual line chart visualizing motion delta and ambient noise dB.
class RealtimeSensorChart extends StatelessWidget {
  const RealtimeSensorChart({
    super.key,
    required this.snapshots,
  });

  final List<SensorSnapshot> snapshots;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (snapshots.isEmpty) {
      return const SizedBox(
        height: 190,
        child: Center(child: Text('Collecting sensor stream...')),
      );
    }

    final latest = snapshots.last;
    final motionSpots = <FlSpot>[];
    final noiseSpots = <FlSpot>[];

    for (var i = 0; i < snapshots.length; i++) {
      final s = snapshots[i];
      motionSpots.add(FlSpot(i.toDouble(), s.linearMotionDelta.clamp(0, 12)));
      // Scale dB (20..100) onto 0..12 axis so both curves align cleanly
      final scaledDb = ((s.ambientNoiseDb - 20) / 80 * 12).clamp(0.0, 12.0);
      noiseSpots.add(FlSpot(i.toDouble(), scaledDb));
    }

    final maxX = math.max(1, snapshots.length - 1).toDouble();
    final showDots = snapshots.length <= 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _LegendItem(
              color: scheme.primary,
              label:
                  'Motion Δ (${latest.linearMotionDelta.toStringAsFixed(2)} m/s²)',
            ),
            _LegendItem(
              color: AppTheme.warning,
              label: 'Noise (${latest.ambientNoiseDb.toStringAsFixed(1)} dB)',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: maxX,
              minY: 0,
              maxY: 12,
              gridData: FlGridData(
                show: true,
                horizontalInterval: 3,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: scheme.outlineVariant.withOpacity(0.3),
                  strokeWidth: 1,
                ),
                drawVerticalLine: false,
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 3,
                    reservedSize: 28,
                    getTitlesWidget: (val, meta) => Text(
                      val.toInt().toString(),
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: motionSpots,
                  isCurved: true,
                  color: scheme.primary,
                  barWidth: 3,
                  dotData: FlDotData(show: showDots),
                  belowBarData: BarAreaData(
                    show: true,
                    color: scheme.primary.withOpacity(0.12),
                  ),
                ),
                LineChartBarData(
                  spots: noiseSpots,
                  isCurved: true,
                  color: AppTheme.warning,
                  barWidth: 2.5,
                  dotData: FlDotData(show: showDots),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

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
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}
