import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/context_prediction.dart';
import '../../domain/entities/detected_context.dart';
import 'context_badge.dart';

/// Displays the AI Prediction Module's next-context forecast, confidence %,
/// estimated activation time, and Smart Policy Preloading controls.
class AiPredictionCard extends StatelessWidget {
  const AiPredictionCard({
    super.key,
    required this.prediction,
    this.currentMode,
    this.onActivatePreloaded,
    this.onToggleDemoRoutine,
    this.autoApplyPredictedPolicy = false,
    this.onToggleAutoApply,
    this.isDemoActive = false,
    this.showRoutines = false,
  });

  final ContextPrediction prediction;
  final CompositeContextMode? currentMode;
  final VoidCallback? onActivatePreloaded;
  final ValueChanged<bool>? onToggleDemoRoutine;
  final bool autoApplyPredictedPolicy;
  final ValueChanged<bool>? onToggleAutoApply;
  final bool isDemoActive;
  final bool showRoutines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final confPct = prediction.confidencePercent;
    final confColor = confPct >= 75
        ? AppTheme.success
        : (confPct >= 55 ? AppTheme.info : AppTheme.warning);
    final preloadedPolicy = prediction.preloadedPolicy;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_graph_rounded, color: scheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI CONTEXT PREDICTION ENGINE',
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
                    color: confColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: confColor.withOpacity(0.35)),
                  ),
                  child: Text(
                    '$confPct% Confidence',
                    style: TextStyle(
                      color: confColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Structured Forecast Summary (Current -> Predicted, Confidence, Activation)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withOpacity(0.42),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withOpacity(0.6),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ForecastFactTile(
                          label: 'Current Context',
                          value: currentMode?.title ?? 'Analyzing...',
                          icon: currentMode != null
                              ? ContextModeVisuals.iconFor(currentMode!)
                              : Icons.sensors_rounded,
                          color: currentMode != null
                              ? ContextModeVisuals.colorFor(
                                  currentMode!,
                                  scheme,
                                )
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ForecastFactTile(
                          label: 'Predicted Next Context',
                          value: prediction.predictedMode.title,
                          icon: ContextModeVisuals.iconFor(
                            prediction.predictedMode,
                          ),
                          color: ContextModeVisuals.colorFor(
                            prediction.predictedMode,
                            scheme,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ForecastFactTile(
                          label: 'Confidence',
                          value: '$confPct%',
                          icon: Icons.verified_rounded,
                          color: confColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ForecastFactTile(
                          label: 'Estimated Activation',
                          value: '${prediction.horizonMinutes} minutes',
                          icon: Icons.schedule_rounded,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ContextModeBadge(
                    mode: prediction.predictedMode,
                    confidence: prediction.confidence,
                  ),
                ),
                const SizedBox(width: 8),
                Chip(
                  avatar: const Icon(Icons.schedule_rounded, size: 15),
                  label: Text(
                    'Est. ${prediction.formattedTargetTime} (~${prediction.horizonMinutes}m)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: prediction.confidence.clamp(0.0, 1.0),
                minHeight: 7,
                color: confColor,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 12),
            _PredictionTimelineGraph(
              prediction: prediction,
              currentMode: currentMode,
              accentColor: confColor,
            ),
            const SizedBox(height: 10),
            Text(
              prediction.rationale,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            if (prediction.featureSignals.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: prediction.featureSignals
                    .map(
                      (s) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s,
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
            if (prediction.topCandidates.length > 1) ...[
              const SizedBox(height: 12),
              Text(
                'Top Forecast Probabilities',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              ...prediction.topCandidates.map(
                (candidate) => Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 148,
                        child: Text(
                          candidate.mode.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: candidate.confidence.clamp(0.0, 1.0),
                            minHeight: 6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 36,
                        child: Text(
                          '${candidate.confidencePercent}%',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (preloadedPolicy != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (prediction.isPreloaded || prediction.isAutoApplied)
                      ? AppTheme.success.withOpacity(0.10)
                      : scheme.surfaceContainerHighest.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (prediction.isPreloaded || prediction.isAutoApplied)
                        ? AppTheme.success.withOpacity(0.40)
                        : scheme.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          prediction.isPreloaded || prediction.isAutoApplied
                              ? Icons.bolt_rounded
                              : Icons.hourglass_bottom_rounded,
                          size: 18,
                          color:
                              prediction.isPreloaded || prediction.isAutoApplied
                                  ? AppTheme.success
                                  : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            prediction.isAutoApplied
                                ? 'Auto-Applied ${prediction.predictedMode.title} Policy'
                                : (prediction.isPreloaded
                                    ? 'Preloaded ${prediction.predictedMode.title} Policy'
                                    : 'Candidate ${prediction.predictedMode.title} Policy'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (prediction.isPreloaded || prediction.isAutoApplied)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.success,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              prediction.isAutoApplied ? 'AUTO-APPLIED' : 'STANDBY',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${preloadedPolicy.name} • ${preloadedPolicy.actionSummary.join(' • ')}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        if (onToggleAutoApply != null)
                          FilterChip(
                            selected: autoApplyPredictedPolicy,
                            onSelected: onToggleAutoApply,
                            label: Text(
                              autoApplyPredictedPolicy
                                  ? 'Auto-Apply: ON'
                                  : 'Manual Approval',
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        if (prediction.isPreloaded &&
                            onActivatePreloaded != null)
                          FilledButton.tonalIcon(
                            onPressed: onActivatePreloaded,
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('Approve & Apply'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (showRoutines && prediction.learnedRoutines.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Learned Behavioral Routines (${prediction.trainingSamplesCount} samples)',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              ...prediction.learnedRoutines.map(
                (routine) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        ContextModeVisuals.iconFor(routine.mode),
                        size: 16,
                        color: ContextModeVisuals.colorFor(
                          routine.mode,
                          scheme,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${routine.formattedTime} • ${routine.mode.title}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${routine.occurrences}x (${(routine.confidence * 100).round()}%)',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (onToggleDemoRoutine != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Model: ${prediction.modelName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => onToggleDemoRoutine!(!isDemoActive),
                    icon: Icon(
                      isDemoActive
                          ? Icons.close_rounded
                          : Icons.directions_walk_rounded,
                      size: 16,
                    ),
                    label: Text(
                      isDemoActive
                          ? 'Exit 9 AM Demo'
                          : 'Test 9 AM Walk Routine',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ForecastFactTile extends StatelessWidget {
  const _ForecastFactTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PredictionTimelineGraph extends StatelessWidget {
  const _PredictionTimelineGraph({
    required this.prediction,
    required this.currentMode,
    required this.accentColor,
  });

  final ContextPrediction prediction;
  final CompositeContextMode? currentMode;
  final Color accentColor;

  List<PredictionTimelinePoint> _effectiveSeries() {
    if (prediction.timelineSeries.isNotEmpty) {
      return prediction.timelineSeries;
    }
    const offsets = [0, 5, 10, 15, 20, 30];
    final peak = prediction.confidence.clamp(0.35, 0.99);
    final horizon = prediction.horizonMinutes.clamp(5, 30).toDouble();
    return offsets.map((m) {
      final dist = (m - horizon).abs();
      final curve = math.exp(-(dist * dist) / 220.0);
      final predProb = (0.22 + (peak - 0.22) * curve).clamp(0.1, 0.99);
      final currProb = (0.78 - 0.55 * (m / 30.0)).clamp(0.12, 0.90);
      return PredictionTimelinePoint(
        offsetMinutes: m,
        label: m == 0 ? 'Now' : '+${m}m',
        predictedModeProbability: predProb,
        currentModeProbability: currProb,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final series = _effectiveSeries();

    final predictedSpots = [
      for (var i = 0; i < series.length; i++)
        FlSpot(i.toDouble(), series[i].predictedModeProbability * 100),
    ];
    final currentSpots = [
      for (var i = 0; i < series.length; i++)
        FlSpot(i.toDouble(), series[i].currentModeProbability * 100),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant.withOpacity(0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Prediction Trajectory Graph',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const Spacer(),
              _LegendDot(
                color: accentColor,
                label: prediction.predictedMode.title.replaceAll(' Mode', ''),
              ),
              if (currentMode != null) ...[
                const SizedBox(width: 10),
                _LegendDot(
                  color: scheme.outline,
                  label: 'Current',
                  dashed: true,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 138,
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
                      reservedSize: 32,
                      getTitlesWidget: (v, _) => Text(
                        '${v.toInt()}%',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (val, _) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= series.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            series[idx].label,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  if (currentMode != null)
                    LineChartBarData(
                      spots: currentSpots,
                      isCurved: true,
                      color: scheme.outline.withOpacity(0.75),
                      dashArray: [5, 4],
                      barWidth: 2,
                      dotData: const FlDotData(show: false),
                    ),
                  LineChartBarData(
                    spots: predictedSpots,
                    isCurved: true,
                    color: accentColor,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: accentColor.withOpacity(0.14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dashed ? 10 : 8,
          height: dashed ? 2 : 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
