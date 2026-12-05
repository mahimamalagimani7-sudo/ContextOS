import 'dart:math' as math;
import 'package:uuid/uuid.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';
import '../../domain/usecases/evaluate_context_usecase.dart';
import 'atomic_context_extractor.dart';
import 'rule_based_context_engine.dart';

class _ModeGaussianPrototype {
  const _ModeGaussianPrototype({
    required this.mode,
    required this.motionMean,
    required this.motionStd,
    required this.noiseMean,
    required this.noiseStd,
    required this.batteryMean,
    required this.batteryStd,
    required this.chargingBias,
    required this.mobileOrGpsBias,
  });

  final CompositeContextMode mode;
  final double motionMean;
  final double motionStd;
  final double noiseMean;
  final double noiseStd;
  final double batteryMean;
  final double batteryStd;
  final double chargingBias;
  final double mobileOrGpsBias;
}

/// Lightweight on-device probabilistic Gaussian Naive Bayes classifier
/// over continuous sensor feature vectors [motion, noiseDb, battery, flags].
class MlLiteContextEngine implements ContextClassifierEngine {
  MlLiteContextEngine({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  @override
  ClassificationEngineType get engineType => ClassificationEngineType.mlLite;

  @override
  List<ContextRule> get rules => RuleBasedContextEngine().rules;

  static const List<_ModeGaussianPrototype> _prototypes = [
    _ModeGaussianPrototype(
      mode: CompositeContextMode.energySavingTravel,
      motionMean: 2.3,
      motionStd: 1.2,
      noiseMean: 76.0,
      noiseStd: 12.0,
      batteryMean: 10.0,
      batteryStd: 6.0,
      chargingBias: -3.0,
      mobileOrGpsBias: 1.0,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.lowBatterySaver,
      motionMean: 0.6,
      motionStd: 1.4,
      noiseMean: 48.0,
      noiseStd: 18.0,
      batteryMean: 10.0,
      batteryStd: 6.0,
      chargingBias: -3.5,
      mobileOrGpsBias: 0.0,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.meeting,
      motionMean: 0.25,
      motionStd: 0.4,
      noiseMean: 34.0,
      noiseStd: 8.0,
      batteryMean: 62.0,
      batteryStd: 28.0,
      chargingBias: -0.2,
      mobileOrGpsBias: -0.6,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.travel,
      motionMean: 2.6,
      motionStd: 1.5,
      noiseMean: 66.0,
      noiseStd: 14.0,
      batteryMean: 58.0,
      batteryStd: 26.0,
      chargingBias: -1.5,
      mobileOrGpsBias: 2.0,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.walking,
      motionMean: 2.0,
      motionStd: 0.9,
      noiseMean: 56.0,
      noiseStd: 14.0,
      batteryMean: 64.0,
      batteryStd: 24.0,
      chargingBias: -1.5,
      mobileOrGpsBias: 0.4,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.collegeMode,
      motionMean: 0.9,
      motionStd: 1.2,
      noiseMean: 42.0,
      noiseStd: 14.0,
      batteryMean: 72.0,
      batteryStd: 22.0,
      chargingBias: -1.2,
      mobileOrGpsBias: 0.1,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.highPerformance,
      motionMean: 0.3,
      motionStd: 0.6,
      noiseMean: 45.0,
      noiseStd: 18.0,
      batteryMean: 75.0,
      batteryStd: 25.0,
      chargingBias: 3.2,
      mobileOrGpsBias: -1.0,
    ),
    _ModeGaussianPrototype(
      mode: CompositeContextMode.normalBalanced,
      motionMean: 0.8,
      motionStd: 1.1,
      noiseMean: 52.0,
      noiseStd: 14.0,
      batteryMean: 65.0,
      batteryStd: 25.0,
      chargingBias: -0.3,
      mobileOrGpsBias: 0.2,
    ),
  ];

  @override
  ContextEvaluation classify(SensorSnapshot snapshot) {
    final atomic = AtomicContextExtractor.extract(snapshot);
    final motion = snapshot.linearMotionDelta;
    final noise = snapshot.ambientNoiseDb;
    final battery = snapshot.batteryLevel.toDouble();

    final logScores = <CompositeContextMode, double>{};
    for (final p in _prototypes) {
      var score = 0.0;
      score += _gaussianLogPdf(motion, p.motionMean, p.motionStd);
      score += _gaussianLogPdf(noise, p.noiseMean, p.noiseStd);
      score += _gaussianLogPdf(battery, p.batteryMean, p.batteryStd);
      score += snapshot.isCharging ? p.chargingBias : -0.3 * p.chargingBias;
      final mobileOrGps =
          snapshot.networkType == NetworkConnectivityType.mobile ||
              snapshot.gpsEnabled;
      score += mobileOrGps ? p.mobileOrGpsBias : -0.2 * p.mobileOrGpsBias;
      if (p.mode == CompositeContextMode.collegeMode) {
        final isMorningCollegeWindow = snapshot.timestamp.weekday <= 5 &&
            snapshot.timestamp.hour >= 8 &&
            snapshot.timestamp.hour < 13 &&
            snapshot.isAtCampus &&
            (atomic.contains(AtomicContext.walking) ||
                atomic.contains(AtomicContext.stationary));
        score += isMorningCollegeWindow ? 4.2 : -6.0;
      }
      logScores[p.mode] = score;
    }

    final maxLog = logScores.values.reduce(math.max);
    final expScores = <CompositeContextMode, double>{
      for (final entry in logScores.entries)
        entry.key: math.exp(entry.value - maxLog),
    };
    final sumExp = expScores.values.fold<double>(0.0, (a, b) => a + b);

    final sorted = expScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final winner = sorted.first;
    final confidence = (winner.value / sumExp).clamp(0.45, 0.99);

    return ContextEvaluation(
      id: _uuid.v4(),
      timestamp: snapshot.timestamp,
      compositeMode: winner.key,
      atomicContexts: atomic,
      confidence: confidence,
      engineType: engineType,
      explanation:
          'ML Naive Bayes posterior ${(confidence * 100).toStringAsFixed(1)}% over feature vector [motion=${motion.toStringAsFixed(2)}, noise=${noise.toStringAsFixed(1)}dB, batt=${snapshot.batteryLevel}%].',
      matchedRuleNames: ['Gaussian Feature Posterior (${winner.key.title})'],
      batteryLevel: snapshot.batteryLevel,
    );
  }

  double _gaussianLogPdf(double x, double mean, double std) {
    final variance = std * std;
    final diff = x - mean;
    return -0.5 * math.log(2 * math.pi * variance) - (diff * diff) / (2 * variance);
  }
}
