import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/emergency_battery_plan.dart';

/// Emergency Battery Guardian card shown when battery falls below 10%.
class EmergencyBatteryGuardianCard extends StatelessWidget {
  const EmergencyBatteryGuardianCard({
    super.key,
    required this.plan,
    required this.onActivatePlan,
  });

  final EmergencyBatteryPlan plan;
  final VoidCallback onActivatePlan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      color: AppTheme.danger.withOpacity(0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppTheme.danger.withOpacity(0.55), width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.battery_alert_rounded,
                  color: AppTheme.danger,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'EMERGENCY BATTERY GUARDIAN',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppTheme.danger,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.9,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.danger,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${plan.currentBatteryPercent}% LEFT',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _StatChip(
                  label: 'Est. Remaining',
                  value: '${plan.estimatedRemainingMinutes}m',
                  color: AppTheme.danger,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  label: 'After Optimization',
                  value: '${plan.optimizedRemainingMinutes}m',
                  color: AppTheme.success,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  label: 'Expected Gain',
                  value: '+${plan.expectedGainMinutes}m (+${plan.expectedGainPercent.round()}%)',
                  color: scheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Recommended Emergency Actions',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            ...plan.recommendedActions.map(
              (action) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      size: 16,
                      color: AppTheme.warning,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        action,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.danger,
                  foregroundColor: Colors.white,
                ),
                onPressed: onActivatePlan,
                icon: const Icon(Icons.shield_rounded),
                label: Text('Activate Emergency Plan (${plan.targetMode.title})'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.30)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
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
    );
  }
}
