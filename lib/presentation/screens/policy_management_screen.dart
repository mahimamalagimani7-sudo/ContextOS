import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/adaptive_policy.dart';
import '../../domain/entities/detected_context.dart';
import '../viewmodels/context_os_viewmodel.dart';
import '../viewmodels/policy_viewmodel.dart';
import '../widgets/context_badge.dart';

/// 5. Policy Management Screen: inspect, toggle, edit, and create adaptive policies.
class PolicyManagementScreen extends ConsumerWidget {
  const PolicyManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policiesAsync = ref.watch(policyViewModelProvider);
    final osState = ref.watch(contextOsViewModelProvider);
    final activePolicy = osState.activePolicyExecution?.policy;
    final preloadedPrediction = osState.currentPrediction;
    final preloadedPolicy =
        (preloadedPrediction?.isPreloaded ?? false)
            ? preloadedPrediction?.preloadedPolicy
            : null;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPolicyEditor(context, ref, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Policy'),
      ),
      body: policiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Failed to load policies: $err')),
        data: (policies) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              if (activePolicy != null)
                Card(
                  color: scheme.primaryContainer.withOpacity(0.45),
                  child: ListTile(
                    leading: Icon(Icons.bolt_rounded, color: scheme.primary),
                    title: Text(
                      'Currently Enforced: ${activePolicy.name}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(activePolicy.actionSummary.join(' • ')),
                  ),
                ),
              if (preloadedPolicy != null &&
                  preloadedPolicy.id != activePolicy?.id)
                Card(
                  color: Colors.teal.withOpacity(0.10),
                  child: ListTile(
                    leading: const Icon(
                      Icons.auto_graph_rounded,
                      color: Colors.teal,
                    ),
                    title: Text(
                      'AI Preloaded Standby: ${preloadedPolicy.name}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      'Predicted ${preloadedPrediction!.predictedMode.title} (${preloadedPrediction.confidencePercent}% confidence) in ~${preloadedPrediction.horizonMinutes}m',
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              ...policies.map((policy) {
                final isActive = activePolicy?.id == policy.id;
                final isPreloaded = preloadedPolicy?.id == policy.id && !isActive;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          policy.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                      if (isActive) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: scheme.primary,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'ACTIVE',
                                            style: TextStyle(
                                              color: scheme.onPrimary,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ] else if (isPreloaded) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.teal,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'PRELOADED',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ContextModeBadge(mode: policy.targetMode),
                                ],
                              ),
                            ),
                            Switch(
                              value: policy.isEnabled,
                              onChanged: (val) => ref
                                  .read(policyViewModelProvider.notifier)
                                  .togglePolicy(policy, val),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          policy.description,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: policy.actionSummary
                              .map(
                                (item) => Chip(
                                  label: Text(item),
                                  labelStyle: const TextStyle(fontSize: 11),
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              'Priority ${policy.priority}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () =>
                                  _openPolicyEditor(context, ref, policy),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('Customize'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openPolicyEditor(
    BuildContext context,
    WidgetRef ref,
    AdaptivePolicy? existing,
  ) async {
    final nameController = TextEditingController(
      text: existing?.name ?? 'Custom Adaptive Policy',
    );
    final descController = TextEditingController(
      text: existing?.description ?? 'User-defined context optimization rule.',
    );
    var targetMode = existing?.targetMode ?? CompositeContextMode.lowBatterySaver;
    var sensorIntervalMs = existing?.sensorIntervalMs ?? 3000;
    var targetBrightness = existing?.targetBrightness ?? 0.4;
    var controlBrightness = existing?.targetBrightness != null;
    var backgroundSync = existing?.backgroundSyncEnabled ?? false;
    var batchSync = existing?.batchNetworkSync ?? true;
    var gpsMode = existing?.gpsMode ?? GpsOptimizationMode.balanced;
    var ringer = existing?.ringerProfile ?? RingerProfile.vibrate;
    var cpuThrottle = existing?.cpuThrottlingEnabled ?? true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      existing == null ? 'Create Policy' : 'Edit Policy',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Policy Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<CompositeContextMode>(
                      value: targetMode,
                      decoration: const InputDecoration(
                        labelText: 'Target Context Mode',
                        border: OutlineInputBorder(),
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
                      onChanged: (v) {
                        if (v != null) setModalState(() => targetMode = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Sensor Update Interval: ${(sensorIntervalMs / 1000).toStringAsFixed(1)}s',
                    ),
                    Slider(
                      value: sensorIntervalMs.toDouble(),
                      min: 1000,
                      max: 6000,
                      divisions: 10,
                      onChanged: (v) =>
                          setModalState(() => sensorIntervalMs = v.round()),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Override Screen Brightness'),
                      value: controlBrightness,
                      onChanged: (v) =>
                          setModalState(() => controlBrightness = v),
                    ),
                    if (controlBrightness)
                      Slider(
                        value: targetBrightness,
                        min: 0.1,
                        max: 1.0,
                        divisions: 9,
                        label: '${(targetBrightness * 100).round()}%',
                        onChanged: (v) =>
                            setModalState(() => targetBrightness = v),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Allow Background Sync'),
                      value: backgroundSync,
                      onChanged: (v) => setModalState(() => backgroundSync = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Batch Network Requests'),
                      value: batchSync,
                      onChanged: (v) => setModalState(() => batchSync = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable CPU Power Throttling'),
                      value: cpuThrottle,
                      onChanged: (v) => setModalState(() => cpuThrottle = v),
                    ),
                    DropdownButtonFormField<GpsOptimizationMode>(
                      value: gpsMode,
                      decoration: const InputDecoration(
                        labelText: 'GPS Optimization',
                        border: OutlineInputBorder(),
                      ),
                      items: GpsOptimizationMode.values
                          .map(
                            (g) => DropdownMenuItem(
                              value: g,
                              child: Text(g.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => gpsMode = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<RingerProfile>(
                      value: ringer,
                      decoration: const InputDecoration(
                        labelText: 'Notification / Ringer Profile',
                        border: OutlineInputBorder(),
                      ),
                      items: RingerProfile.values
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(r.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => ringer = v);
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          final policy = AdaptivePolicy(
                            id: existing?.id ?? const Uuid().v4(),
                            name: nameController.text.trim().isEmpty
                                ? 'Custom Policy'
                                : nameController.text.trim(),
                            description: descController.text.trim(),
                            targetMode: targetMode,
                            isEnabled: existing?.isEnabled ?? true,
                            priority: existing?.priority ?? 85,
                            sensorIntervalMs: sensorIntervalMs,
                            targetBrightness:
                                controlBrightness ? targetBrightness : null,
                            backgroundSyncEnabled: backgroundSync,
                            batchNetworkSync: batchSync,
                            gpsMode: gpsMode,
                            ringerProfile: ringer,
                            cpuThrottlingEnabled: cpuThrottle,
                            updatedAt: DateTime.now(),
                          );
                          await ref
                              .read(policyViewModelProvider.notifier)
                              .savePolicy(policy);
                          await ref
                              .read(contextOsViewModelProvider.notifier)
                              .refreshCycle();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: const Text('Save Policy'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
