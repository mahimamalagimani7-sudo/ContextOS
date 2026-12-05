import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/detected_context.dart';

/// Dashboard panel presenting intelligent, actionable context optimizations
/// with Recommendation, Reason, and Estimated Benefit.
class AiRecommendationPanel extends StatelessWidget {
  const AiRecommendationPanel({
    super.key,
    required this.recommendations,
    required this.onApply,
    required this.onDismiss,
  });

  final List<AiRecommendation> recommendations;
  final ValueChanged<AiRecommendation> onApply;
  final ValueChanged<String> onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: scheme.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'AI Recommendation Panel',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (recommendations.isNotEmpty)
              Chip(
                label: Text(
                  '${recommendations.length} insights',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (recommendations.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: AppTheme.success),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'All active recommendations addressed. ContextOS is continuously monitoring.',
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...recommendations.map(
            (rec) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer.withOpacity(0.55),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.tips_and_updates_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.success.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Benefit: ${rec.benefitSummary}',
                                  style: const TextStyle(
                                    color: AppTheme.success,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Reason: ${rec.rationale}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => onDismiss(rec.id),
                          child: const Text('Dismiss'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: () => onApply(rec),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(rec.actionLabel),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
