import 'sensor_snapshot.dart';

/// Granular single-dimension contexts detected from sensor streams.
enum AtomicContext {
  walking('Walking', 'Motion'),
  running('Running', 'Motion'),
  stationary('Stationary', 'Motion'),
  quietEnvironment('Quiet Environment', 'Audio'),
  noisyEnvironment('Noisy Environment', 'Audio'),
  lowBattery('Low Battery', 'Power'),
  charging('Charging', 'Power'),
  connectedToWifi('Connected to WiFi', 'Network'),
  mobileDataMode('Mobile Data Mode', 'Network'),
  offlineMode('Offline', 'Network'),
  gpsActive('GPS Enabled', 'Location'),
  atCampus('At Campus', 'Location');

  const AtomicContext(this.label, this.category);
  final String label;
  final String category;
}

/// High-level composite user/device modes derived by the classification engine.
enum CompositeContextMode {
  energySavingTravel(
    'Energy Saving Travel Mode',
    'Moving in a noisy environment with low battery; maximizing endurance.',
  ),
  lowBatterySaver(
    'Low Battery Mode',
    'Battery below threshold; throttling background sync, brightness, and polling.',
  ),
  meeting(
    'Meeting Mode',
    'Stationary in a quiet environment; silencing alerts with vibration enabled.',
  ),
  travel(
    'Travel Mode',
    'Active movement with mobile data/GPS; optimizing location & batch sync.',
  ),
  walking(
    'Walking Mode',
    'Active walking commute; balanced GPS navigation, adaptive audio & battery-aware sync.',
  ),
  collegeMode(
    'College Mode',
    'Weekday morning campus profile; silences alerts, reduces distractions, enables Focus Mode & optimizes battery.',
  ),
  highPerformance(
    'High Performance Mode',
    'Plugged into power on WiFi; full sensor resolution and unrestricted sync.',
  ),
  quietFocus(
    'Quiet Focus Mode',
    'Stationary in a low-noise space; balanced efficiency and reduced distractions.',
  ),
  normalBalanced(
    'Normal Balanced Mode',
    'Standard operating profile with adaptive telemetry monitoring.',
  ),
  manualOverride(
    'Manual Override',
    'User manually locked device behavior profile.',
  );

  const CompositeContextMode(this.title, this.description);
  final String title;
  final String description;
}

/// Classification engine strategy currently producing detections.
enum ClassificationEngineType {
  ruleBased('Rule-Based Engine'),
  mlLite('ML Classifier (Naive Bayes)');

  const ClassificationEngineType(this.label);
  final String label;
}

/// Declarative context rule used by the rule-based engine.
class ContextRule {
  const ContextRule({
    required this.id,
    required this.name,
    required this.expression,
    required this.priority,
    required this.targetMode,
    required this.predicate,
  });

  final String id;
  final String name;
  final String expression;
  final int priority;
  final CompositeContextMode targetMode;
  final bool Function(SensorSnapshot snapshot, Set<AtomicContext> atomic)
      predicate;
}

/// Complete classification output produced for a sensor snapshot.
class ContextEvaluation {
  const ContextEvaluation({
    required this.id,
    required this.timestamp,
    required this.compositeMode,
    required this.atomicContexts,
    required this.confidence,
    required this.engineType,
    required this.explanation,
    required this.matchedRuleNames,
    required this.batteryLevel,
  });

  final String id;
  final DateTime timestamp;
  final CompositeContextMode compositeMode;
  final Set<AtomicContext> atomicContexts;
  final double confidence;
  final ClassificationEngineType engineType;
  final String explanation;
  final List<String> matchedRuleNames;
  final int batteryLevel;

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'composite_mode': compositeMode.name,
        'atomic_contexts': atomicContexts.map((e) => e.name).join(','),
        'confidence': confidence,
        'engine_type': engineType.name,
        'explanation': explanation,
        'matched_rules': matchedRuleNames.join('|'),
        'battery_level': batteryLevel,
      };

  factory ContextEvaluation.fromMap(Map<String, dynamic> map) {
    final atomicRaw = (map['atomic_contexts'] as String? ?? '')
        .split(',')
        .where((s) => s.isNotEmpty);
    final rulesRaw = (map['matched_rules'] as String? ?? '')
        .split('|')
        .where((s) => s.isNotEmpty)
        .toList();

    return ContextEvaluation(
      id: map['id'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      compositeMode: CompositeContextMode.values.firstWhere(
        (e) => e.name == map['composite_mode'],
        orElse: () => CompositeContextMode.normalBalanced,
      ),
      atomicContexts: atomicRaw
          .map(
            (name) => AtomicContext.values.firstWhere(
              (e) => e.name == name,
              orElse: () => AtomicContext.stationary,
            ),
          )
          .toSet(),
      confidence: (map['confidence'] as num).toDouble(),
      engineType: ClassificationEngineType.values.firstWhere(
        (e) => e.name == map['engine_type'],
        orElse: () => ClassificationEngineType.ruleBased,
      ),
      explanation: map['explanation'] as String? ?? '',
      matchedRuleNames: rulesRaw,
      batteryLevel: (map['battery_level'] as num?)?.toInt() ?? 50,
    );
  }
}

/// Smart contextual suggestion presented in the AI Recommendation Panel.
class AiRecommendation {
  const AiRecommendation({
    required this.id,
    required this.title,
    required this.rationale,
    required this.estimatedBatteryGainPercent,
    required this.recommendedMode,
    this.estimatedBenefitText,
    this.actionLabel = 'Apply',
    this.targetBrightness,
    this.disableBackgroundSync = false,
  });

  final String id;
  final String title;
  final String rationale;
  final double estimatedBatteryGainPercent;
  final CompositeContextMode recommendedMode;
  final String? estimatedBenefitText;
  final String actionLabel;
  final double? targetBrightness;
  final bool disableBackgroundSync;

  String get benefitSummary =>
      estimatedBenefitText ??
      'Save ${estimatedBatteryGainPercent.round()}% battery';
}
