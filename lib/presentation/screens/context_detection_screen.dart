import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/detected_context.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../viewmodels/settings_viewmodel.dart';
import '../widgets/ai_prediction_card.dart';
import '../widgets/context_badge.dart';

/// 4. Context Detection Screen: Rule-Based vs ML Classifier inspection,
/// active rule evaluation breakdown, and SQLite/Firebase context history logs.
class ContextDetectionScreen extends ConsumerWidget {
  const ContextDetectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final osState = ref.watch(contextOsViewModelProvider);
    final settings = ref.watch(settingsViewModelProvider);
    final evaluation = osState.currentEvaluation;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Classification Engine Selector
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Classification Engine',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                SegmentedButton<ClassificationEngineType>(
                  segments: const [
                    ButtonSegment(
                      value: ClassificationEngineType.ruleBased,
                      icon: Icon(Icons.rule_rounded),
                      label: Text('Rule Engine'),
                    ),
                    ButtonSegment(
                      value: ClassificationEngineType.mlLite,
                      icon: Icon(Icons.psychology_rounded),
                      label: Text('ML Classifier'),
                    ),
                  ],
                  selected: {settings.engineType},
                  onSelectionChanged: (sel) => ref
                      .read(settingsViewModelProvider.notifier)
                      .setEngineType(sel.first),
                ),
                if (evaluation != null) ...[
                  const SizedBox(height: 14),
                  ContextModeBadge(
                    mode: evaluation.compositeMode,
                    confidence: evaluation.confidence,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    evaluation.explanation,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // AI Next-Context Prediction & Learned Behavioral Routines
        if (settings.aiPredictionEnabled && osState.currentPrediction != null) ...[
          AiPredictionCard(
            prediction: osState.currentPrediction!,
            currentMode: evaluation?.compositeMode,
            autoApplyPredictedPolicy: settings.autoApplyPredictedPolicy,
            onToggleAutoApply: (val) => ref
                .read(settingsViewModelProvider.notifier)
                .setAutoApplyPredictedPolicy(val),
            isDemoActive: osState.isDemoRoutineActive,
            showRoutines: true,
            onActivatePreloaded: () => ref
                .read(contextOsViewModelProvider.notifier)
                .activatePreloadedPolicy(),
            onToggleDemoRoutine: (enabled) => ref
                .read(contextOsViewModelProvider.notifier)
                .toggleDemoRoutine(enabled),
          ),
          const SizedBox(height: 12),
        ],

        // Atomic Context Tags
        if (evaluation != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detected Atomic Contexts',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AtomicContext.values.map((atomic) {
                      final active = evaluation.atomicContexts.contains(atomic);
                      return FilterChip(
                        selected: active,
                        onSelected: null,
                        label: Text(atomic.label),
                        selectedColor: scheme.primaryContainer,
                        checkmarkColor: scheme.primary,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 12),

        // Rule Evaluation Matrix
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rule Evaluation Matrix',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                ...osState.rules.map((rule) {
                  final matched =
                      evaluation?.matchedRuleNames.contains(rule.name) ?? false;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      matched
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: matched ? AppTheme.success : scheme.outline,
                    ),
                    title: Text(
                      '${rule.name} (P${rule.priority})',
                      style: TextStyle(
                        fontWeight:
                            matched ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      rule.expression,
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Context History Logs
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Context History Logs (${osState.contextHistory.length})',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (osState.contextHistory.isNotEmpty)
              TextButton.icon(
                onPressed: () =>
                    ref.read(contextOsViewModelProvider.notifier).clearAllLogs(),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 6),

        if (osState.contextHistory.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text('No context transitions recorded yet.'),
              ),
            ),
          )
        else
          ...osState.contextHistory.take(25).map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      ContextModeVisuals.iconFor(item.compositeMode),
                      color: ContextModeVisuals.colorFor(
                        item.compositeMode,
                        scheme,
                      ),
                    ),
                    title: Text(
                      item.compositeMode.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${Formatters.dateTimeShort(item.timestamp)} • ${item.engineType.label} • Batt ${item.batteryLevel}%\n${item.atomicContexts.map((a) => a.label).join(', ')}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Text(
                      '${(item.confidence * 100).round()}%',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    isThreeLine: true,
                  ),
                ),
              ),
      ],
    );
  }
}
