import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';

/// Dashboard card showcasing Student / College Mode activation rules,
/// automated distraction-blocking actions, and quick campus geofence controls.
class CollegeModeCard extends StatelessWidget {
  const CollegeModeCard({
    super.key,
    required this.snapshot,
    required this.evaluation,
    required this.settings,
    required this.onToggleSimulateCampus,
    required this.onActivateCollegeMode,
    this.onConfigureCampusLocation,
  });

  final SensorSnapshot snapshot;
  final ContextEvaluation evaluation;
  final AppSettings settings;
  final ValueChanged<bool> onToggleSimulateCampus;
  final VoidCallback onActivateCollegeMode;
  final VoidCallback? onConfigureCampusLocation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCollegeActive =
        evaluation.compositeMode == CompositeContextMode.collegeMode;

    final isMorning =
        snapshot.timestamp.hour >= AppConstants.collegeMorningStartHour &&
            snapshot.timestamp.hour < AppConstants.collegeMorningEndHour;
    final isWeekday = snapshot.timestamp.weekday <= 5;
    final isNearCampus =
        evaluation.atomicContexts.contains(AtomicContext.atCampus) ||
            snapshot.isAtCampus;
    final isWalkingOrStationary =
        evaluation.atomicContexts.contains(AtomicContext.walking) ||
            evaluation.atomicContexts.contains(AtomicContext.stationary);

    const accent = Colors.indigo;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isCollegeActive
              ? accent.withOpacity(0.55)
              : scheme.outlineVariant.withOpacity(0.65),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Student / College Mode',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        '${settings.campusName} • ${settings.campusRadiusMeters.round()}m geofence',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
                    color: (isCollegeActive ? AppTheme.success : accent)
                        .withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isCollegeActive ? 'ACTIVE' : 'STANDBY',
                    style: TextStyle(
                      color: isCollegeActive ? AppTheme.success : accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Activation Rules',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _RuleStatusChip(
                  label: 'Morning Time (8AM–1PM)',
                  met: isMorning,
                ),
                _RuleStatusChip(
                  label: 'Weekday (Mon–Fri)',
                  met: isWeekday,
                ),
                _RuleStatusChip(
                  label: 'Near Campus Location',
                  met: isNearCampus,
                ),
                _RuleStatusChip(
                  label: 'Walking or Stationary',
                  met: isWalkingOrStationary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Automated Actions',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _ActionPill(
                  icon: Icons.notifications_off_rounded,
                  label: 'Silence Non-Essential Notifications',
                  active: isCollegeActive,
                ),
                _ActionPill(
                  icon: Icons.do_not_disturb_on_rounded,
                  label: 'Enable Focus Mode',
                  active: isCollegeActive,
                ),
                _ActionPill(
                  icon: Icons.battery_saver_rounded,
                  label: 'Optimize Battery Usage',
                  active: isCollegeActive,
                ),
                _ActionPill(
                  icon: Icons.app_blocking_rounded,
                  label: 'Restrict Background Sync & Apps',
                  active: isCollegeActive,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilterChip(
                    selected: settings.simulateAtCampus,
                    onSelected: onToggleSimulateCampus,
                    avatar: const Icon(Icons.location_on_rounded, size: 16),
                    label: Text(
                      settings.simulateAtCampus
                          ? 'At Campus: ON'
                          : 'Simulate Campus',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                if (onConfigureCampusLocation != null)
                  TextButton.icon(
                    onPressed: onConfigureCampusLocation,
                    icon: const Icon(Icons.edit_location_alt_outlined, size: 17),
                    label: const Text('Location'),
                  ),
                if (!isCollegeActive)
                  FilledButton.tonal(
                    onPressed: onActivateCollegeMode,
                    child: const Text('Enable'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleStatusChip extends StatelessWidget {
  const _RuleStatusChip({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = met ? AppTheme.success : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: met
            ? AppTheme.success.withOpacity(0.12)
            : scheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: met
              ? AppTheme.success.withOpacity(0.35)
              : scheme.outlineVariant.withOpacity(0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            met ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: met ? AppTheme.success : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? Colors.indigo : scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(active ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
