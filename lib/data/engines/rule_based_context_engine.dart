import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';
import '../../domain/usecases/evaluate_context_usecase.dart';
import 'atomic_context_extractor.dart';

/// Priority-ordered rule-based context classification engine.
class RuleBasedContextEngine implements ContextClassifierEngine {
  RuleBasedContextEngine({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  @override
  ClassificationEngineType get engineType => ClassificationEngineType.ruleBased;

  @override
  List<ContextRule> get rules => _rules;

  static final List<ContextRule> _rules = [
    ContextRule(
      id: 'rule_energy_saving_travel',
      name: 'Energy Saving Travel Rule',
      expression:
          'IF Walking AND Noisy Environment AND Battery < 15% THEN Energy Saving Travel Mode',
      priority: 100,
      targetMode: CompositeContextMode.energySavingTravel,
      predicate: (s, atomic) =>
          (atomic.contains(AtomicContext.walking) ||
              atomic.contains(AtomicContext.running)) &&
          atomic.contains(AtomicContext.noisyEnvironment) &&
          s.batteryLevel < AppConstants.lowBatteryThreshold &&
          !s.isCharging,
    ),
    ContextRule(
      id: 'rule_low_battery',
      name: 'Low Battery Preservation Rule',
      expression:
          'IF Battery < 15% AND NOT Charging THEN Low Battery Mode',
      priority: 90,
      targetMode: CompositeContextMode.lowBatterySaver,
      predicate: (s, atomic) =>
          s.batteryLevel < AppConstants.lowBatteryThreshold && !s.isCharging,
    ),
    ContextRule(
      id: 'rule_high_performance',
      name: 'Plugged & WiFi Performance Rule',
      expression:
          'IF Charging AND Connected to WiFi THEN High Performance Mode',
      priority: 75,
      targetMode: CompositeContextMode.highPerformance,
      predicate: (s, atomic) =>
          atomic.contains(AtomicContext.charging) &&
          atomic.contains(AtomicContext.connectedToWifi),
    ),
    ContextRule(
      id: 'rule_college_mode',
      name: 'Student / College Campus Rule',
      expression:
          'IF Weekday AND Morning (8AM-1PM) AND (Walking OR Stationary) AND At Campus THEN College Mode',
      priority: 72,
      targetMode: CompositeContextMode.collegeMode,
      predicate: (s, atomic) =>
          s.timestamp.weekday <= 5 &&
          s.timestamp.hour >= AppConstants.collegeMorningStartHour &&
          s.timestamp.hour < AppConstants.collegeMorningEndHour &&
          (atomic.contains(AtomicContext.walking) ||
              atomic.contains(AtomicContext.stationary)) &&
          atomic.contains(AtomicContext.atCampus),
    ),
    ContextRule(
      id: 'rule_travel_mode',
      name: 'Active Commute & Navigation Rule',
      expression:
          'IF (Walking OR Running) AND (Mobile Data OR GPS Enabled) THEN Travel Mode',
      priority: 70,
      targetMode: CompositeContextMode.travel,
      predicate: (s, atomic) =>
          (atomic.contains(AtomicContext.walking) ||
              atomic.contains(AtomicContext.running)) &&
          (atomic.contains(AtomicContext.mobileDataMode) ||
              atomic.contains(AtomicContext.gpsActive)),
    ),
    ContextRule(
      id: 'rule_walking_mode',
      name: 'Walking Activity Rule',
      expression: 'IF Walking THEN Walking Mode',
      priority: 68,
      targetMode: CompositeContextMode.walking,
      predicate: (s, atomic) => atomic.contains(AtomicContext.walking),
    ),
    ContextRule(
      id: 'rule_meeting_mode',
      name: 'Meeting & Etiquette Rule',
      expression:
          'IF Stationary AND Quiet Environment AND Active Use THEN Meeting Mode',
      priority: 65,
      targetMode: CompositeContextMode.meeting,
      predicate: (s, atomic) =>
          atomic.contains(AtomicContext.stationary) &&
          atomic.contains(AtomicContext.quietEnvironment) &&
          s.activityState == DeviceActivityState.active,
    ),
    ContextRule(
      id: 'rule_quiet_focus',
      name: 'Quiet Environment Focus Rule',
      expression:
          'IF Stationary AND Quiet Environment THEN Quiet Focus Mode',
      priority: 50,
      targetMode: CompositeContextMode.quietFocus,
      predicate: (s, atomic) =>
          atomic.contains(AtomicContext.stationary) &&
          atomic.contains(AtomicContext.quietEnvironment),
    ),
  ];

  @override
  ContextEvaluation classify(SensorSnapshot snapshot) {
    final atomic = AtomicContextExtractor.extract(snapshot);
    final matched = _rules
        .where((r) => r.predicate(snapshot, atomic))
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));

    final topRule = matched.isNotEmpty ? matched.first : null;
    final mode = topRule?.targetMode ?? CompositeContextMode.normalBalanced;
    final confidence = topRule != null
        ? (0.86 + (matched.length.clamp(1, 3) * 0.04)).clamp(0.0, 0.99)
        : 0.78;

    final explanation = topRule != null
        ? 'Matched ${topRule.name}: ${topRule.expression}'
        : 'No specialized rule triggered; applying Normal Balanced Mode.';

    return ContextEvaluation(
      id: _uuid.v4(),
      timestamp: snapshot.timestamp,
      compositeMode: mode,
      atomicContexts: atomic,
      confidence: confidence,
      engineType: engineType,
      explanation: explanation,
      matchedRuleNames: matched.map((r) => r.name).toList(),
      batteryLevel: snapshot.batteryLevel,
    );
  }
}
