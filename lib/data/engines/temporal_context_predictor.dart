import 'dart:math' as math;
import 'package:uuid/uuid.dart';
import '../../domain/entities/context_prediction.dart';
import '../../domain/entities/detected_context.dart';
import '../../domain/entities/sensor_snapshot.dart';
import '../../domain/usecases/predict_next_context_usecase.dart';

/// Lightweight on-device ML predictor combining:
/// 1. Online Multinomial Softmax Logistic Classifier over cyclic time-of-day harmonics,
///    day-of-week encodings, previous context state, and battery/GPS precursors.
/// 2. Temporal Gaussian Kernel Routine Density over historical transition timestamps.
/// 3. First-Order Markov Context Transition Model with Laplace smoothing.
///
/// Designed for pure-Dart on-device execution without native TFLite binary dependencies.
class TemporalContextPredictor implements ContextPredictorModel {
  TemporalContextPredictor({Uuid? uuid}) : _uuid = uuid ?? const Uuid() {
    _resetParameters();
  }

  final Uuid _uuid;

  static final List<CompositeContextMode> _modes = CompositeContextMode.values
      .where((m) => m != CompositeContextMode.manualOverride)
      .toList(growable: false);

  /// Feature vector dimension:
  /// 6 cyclic time-of-day harmonics + 3 weekday features + K prev-mode one-hot + 3 sensor precursors + 1 bias
  static final int _featureDim = 6 + 3 + _modes.length + 3 + 1;

  late List<List<double>> _weights;
  final Map<CompositeContextMode, Map<CompositeContextMode, double>>
      _transitionCounts = {};
  List<ContextEvaluation> _sortedHistory = const [];
  int _lastHistorySignature = -1;

  @override
  String get modelName => 'Temporal Softmax + Markov ML Predictor';

  void _resetParameters() {
    _weights = List.generate(
      _modes.length,
      (_) => List<double>.filled(_featureDim, 0.0),
    );
    _transitionCounts.clear();
    for (final from in _modes) {
      _transitionCounts[from] = {for (final to in _modes) to: 0.5};
    }
  }

  @override
  void train(List<ContextEvaluation> history) {
    final signature = Object.hash(
      history.length,
      Object.hashAll(history.map((e) => e.id)),
    );
    if (signature == _lastHistorySignature) {
      return;
    }
    _lastHistorySignature = signature;

    _resetParameters();

    final filtered = history
        .where((e) => e.compositeMode != CompositeContextMode.manualOverride)
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    _sortedHistory = filtered;
    if (filtered.isEmpty) return;

    // Build Markov transition matrix across historical transitions.
    for (var i = 1; i < filtered.length; i++) {
      final prev = filtered[i - 1].compositeMode;
      final next = filtered[i].compositeMode;
      final row = _transitionCounts[prev];
      if (row != null && row.containsKey(next)) {
        row[next] = (row[next] ?? 0.5) + 1.0;
      }
    }

    // Prepare supervised samples (x_i -> y_i) for online multinomial softmax training.
    final samples = <({List<double> x, int y})>[];
    for (var i = 0; i < filtered.length; i++) {
      final current = filtered[i];
      final prevMode = i > 0 ? filtered[i - 1].compositeMode : null;
      final x = _extractFeatures(
        targetTime: current.timestamp,
        prevMode: prevMode,
        batteryLevel: current.batteryLevel,
        isCharging: current.atomicContexts.contains(AtomicContext.charging),
        gpsEnabled: current.atomicContexts.contains(AtomicContext.gpsActive),
      );
      final targetIdx = _modes.indexOf(current.compositeMode);
      if (targetIdx >= 0) {
        samples.add((x: x, y: targetIdx));
      }
    }

    if (samples.isEmpty) return;

    // Mini-batch / SGD epochs with L2 weight decay for fast on-device convergence.
    const epochs = 24;
    const learningRate = 0.14;
    const l2Decay = 0.002;

    for (var epoch = 0; epoch < epochs; epoch++) {
      final lr = learningRate / (1.0 + epoch * 0.08);
      for (final sample in samples) {
        final logits = _computeLogits(sample.x);
        final probs = _softmax(logits);

        for (var k = 0; k < _modes.length; k++) {
          final target = k == sample.y ? 1.0 : 0.0;
          final error = probs[k] - target;
          final row = _weights[k];
          for (var j = 0; j < _featureDim; j++) {
            row[j] -= lr * (error * sample.x[j] + l2Decay * row[j]);
          }
        }
      }
    }
  }

  @override
  ContextPrediction predict({
    required DateTime now,
    required ContextEvaluation? currentEvaluation,
    required SensorSnapshot? currentSnapshot,
    required List<ContextEvaluation> history,
    bool isDemoSimulation = false,
  }) {
    train(history);

    final currentMode = currentEvaluation?.compositeMode;
    final battery = currentSnapshot?.batteryLevel ??
        currentEvaluation?.batteryLevel ??
        70;
    final isCharging = currentSnapshot?.isCharging ??
        currentEvaluation?.atomicContexts.contains(AtomicContext.charging) ??
        false;
    final gpsEnabled = currentSnapshot?.gpsEnabled ??
        currentEvaluation?.atomicContexts.contains(AtomicContext.gpsActive) ??
        false;

    // Evaluate over upcoming 5..30 min lookahead offsets to anticipate imminent routines
    // (e.g., at 08:52 AM, anticipate a learned 09:00 AM Walking Mode transition).
    const lookaheadOffsets = [5, 10, 15, 25];
    final aggregatedScores = List<double>.filled(_modes.length, 0.0);
    final bestTargetMinuteOffset = List<int>.filled(_modes.length, 10);
    final bestOffsetEvidence = List<double>.filled(_modes.length, -1e9);

    for (final offsetMin in lookaheadOffsets) {
      final targetTime = now.add(Duration(minutes: offsetMin));
      final x = _extractFeatures(
        targetTime: targetTime,
        prevMode: currentMode,
        batteryLevel: battery,
        isCharging: isCharging,
        gpsEnabled: gpsEnabled,
      );

      final softmaxLogits = _computeLogits(x);
      final temporalScores = _temporalKernelLogScores(targetTime, now);
      final markovScores = _markovLogScores(currentMode);
      final circadianPriors = _baselineCircadianPriors(
        targetTime,
        battery: battery,
        isCharging: isCharging,
      );

      final historyWeight = (_sortedHistory.length / 8.0).clamp(0.0, 1.0);
      final priorWeight = 1.0 - (0.75 * historyWeight);

      for (var k = 0; k < _modes.length; k++) {
        var combined = 0.0;
        combined += (0.55 + 0.55 * historyWeight) * softmaxLogits[k];
        combined += (1.85 * historyWeight) * temporalScores[k];
        combined += (0.65 * historyWeight) * markovScores[k];
        combined += priorWeight * circadianPriors[k];

        // Encourage predicting the *next* transition if a different mode has strong
        // upcoming evidence while user is currently in another state.
        if (currentMode != null && _modes[k] == currentMode) {
          combined -= 0.45 * historyWeight;
        }

        // Low-battery safety bias when battery is actually draining low.
        if (battery < 18 &&
            !isCharging &&
            (_modes[k] == CompositeContextMode.lowBatterySaver ||
                _modes[k] == CompositeContextMode.energySavingTravel)) {
          combined += 0.9;
        }

        aggregatedScores[k] += combined / lookaheadOffsets.length;
        if (combined > bestOffsetEvidence[k]) {
          bestOffsetEvidence[k] = combined;
          bestTargetMinuteOffset[k] = offsetMin;
        }
      }
    }

    final probs = _softmax(aggregatedScores);
    final ranked = <PredictedModeScore>[
      for (var k = 0; k < _modes.length; k++)
        PredictedModeScore(mode: _modes[k], confidence: probs[k]),
    ]..sort((a, b) => b.confidence.compareTo(a.confidence));

    final top = ranked.first;
    final predictedMode = top.mode;
    final topIdx = _modes.indexOf(predictedMode);
    final currentIdx = currentMode != null ? _modes.indexOf(currentMode) : -1;
    final estimatedTarget = _estimateTransitionTime(
      now: now,
      mode: predictedMode,
      fallbackOffsetMinutes: bestTargetMinuteOffset[topIdx],
    );
    final horizonMinutes =
        estimatedTarget.difference(now).inMinutes.clamp(1, 60);

    final timelineSeries = _buildTimelineSeries(
      now: now,
      currentMode: currentMode,
      predictedIdx: topIdx,
      currentIdx: currentIdx,
      battery: battery,
      isCharging: isCharging,
      gpsEnabled: gpsEnabled,
      horizonMinutes: horizonMinutes,
      peakConfidence: top.confidence,
    );

    final routines = extractLearnedRoutines(_sortedHistory);
    final matchingRoutine = routines
        .cast<BehavioralRoutinePattern?>()
        .firstWhere((r) => r?.mode == predictedMode, orElse: () => null);

    final signals = _buildFeatureSignals(
      now: now,
      targetTime: estimatedTarget,
      currentMode: currentMode,
      predictedMode: predictedMode,
      matchingRoutine: matchingRoutine,
      battery: battery,
      isCharging: isCharging,
    );

    final rationale = _buildRationale(
      predictedMode: predictedMode,
      confidence: top.confidence,
      currentMode: currentMode,
      targetTime: estimatedTarget,
      matchingRoutine: matchingRoutine,
      historyCount: _sortedHistory.length,
    );

    return ContextPrediction(
      id: _uuid.v4(),
      predictedMode: predictedMode,
      confidence: top.confidence,
      generatedAt: now,
      targetTime: estimatedTarget,
      horizonMinutes: horizonMinutes,
      modelName: modelName,
      rationale: rationale,
      topCandidates: ranked.take(3).toList(),
      featureSignals: signals,
      trainingSamplesCount: _sortedHistory.length,
      isDemoSimulation: isDemoSimulation,
      learnedRoutines: routines,
      timelineSeries: timelineSeries,
    );
  }

  List<PredictionTimelinePoint> _buildTimelineSeries({
    required DateTime now,
    required CompositeContextMode? currentMode,
    required int predictedIdx,
    required int currentIdx,
    required int battery,
    required bool isCharging,
    required bool gpsEnabled,
    required int horizonMinutes,
    required double peakConfidence,
  }) {
    const offsets = [0, 5, 10, 15, 20, 30];
    final historyWeight = (_sortedHistory.length / 8.0).clamp(0.0, 1.0);
    final priorWeight = 1.0 - (0.75 * historyWeight);
    final points = <PredictionTimelinePoint>[];

    for (final offsetMin in offsets) {
      final targetTime = now.add(Duration(minutes: offsetMin));
      final x = _extractFeatures(
        targetTime: targetTime,
        prevMode: currentMode,
        batteryLevel: battery,
        isCharging: isCharging,
        gpsEnabled: gpsEnabled,
      );
      final softmaxLogits = _computeLogits(x);
      final temporalScores = _temporalKernelLogScores(targetTime, now);
      final markovScores = _markovLogScores(currentMode);
      final circadianPriors = _baselineCircadianPriors(
        targetTime,
        battery: battery,
        isCharging: isCharging,
      );

      final combined = List<double>.filled(_modes.length, 0.0);
      for (var k = 0; k < _modes.length; k++) {
        var c = 0.0;
        c += (0.55 + 0.55 * historyWeight) * softmaxLogits[k];
        c += (1.85 * historyWeight) * temporalScores[k];
        c += (0.65 * historyWeight) * markovScores[k];
        c += priorWeight * circadianPriors[k];
        if (currentMode != null && _modes[k] == currentMode && offsetMin > 0) {
          c -= 0.45 * historyWeight * (offsetMin / 15.0).clamp(0.3, 1.2);
        }
        if (battery < 18 &&
            !isCharging &&
            (_modes[k] == CompositeContextMode.lowBatterySaver ||
                _modes[k] == CompositeContextMode.energySavingTravel)) {
          c += 0.9;
        }
        combined[k] = c;
      }

      final probs = _softmax(combined);
      // Smoothly anchor near peakConfidence around the estimated activation horizon.
      final distFromHorizon = (offsetMin - horizonMinutes).abs();
      final horizonBoost =
          offsetMin == 0 ? 0.0 : math.exp(-(distFromHorizon * distFromHorizon) / 140.0);
      final predProb = (probs[predictedIdx] * (1 - 0.35 * horizonBoost) +
              peakConfidence * (0.35 * horizonBoost))
          .clamp(0.05, 0.99);
      final currProb = currentIdx >= 0
          ? probs[currentIdx].clamp(0.03, 0.98)
          : (1.0 - predProb).clamp(0.05, 0.95);

      points.add(
        PredictionTimelinePoint(
          offsetMinutes: offsetMin,
          label: offsetMin == 0 ? 'Now' : '+${offsetMin}m',
          predictedModeProbability: predProb,
          currentModeProbability: currProb,
        ),
      );
    }
    return points;
  }

  /// Extracts human-readable recurring behavioral routines from historical logs.
  List<BehavioralRoutinePattern> extractLearnedRoutines(
    List<ContextEvaluation> history,
  ) {
    if (history.isEmpty) return const [];

    // Group observations by (mode, 30-minute time bucket).
    final buckets =
        <(CompositeContextMode, int), List<ContextEvaluation>>{};
    for (final entry in history) {
      if (entry.compositeMode == CompositeContextMode.manualOverride) continue;
      final minuteOfDay = entry.timestamp.hour * 60 + entry.timestamp.minute;
      final bucket = (minuteOfDay / 30).round() % 48;
      buckets.putIfAbsent((entry.compositeMode, bucket), () => []).add(entry);
    }

    final routines = <BehavioralRoutinePattern>[];
    for (final entry in buckets.entries) {
      final list = entry.value;
      if (list.length < 2 && history.length >= 4) continue;
      final avgMin = list
              .map((e) => e.timestamp.hour * 60 + e.timestamp.minute)
              .reduce((a, b) => a + b) /
          list.length;
      final roundedMin = avgMin.round() % 1440;
      final weekdayCount =
          list.where((e) => e.timestamp.weekday <= 5).length;
      final conf = (0.55 + (list.length / (history.length + 2)) * 0.9)
          .clamp(0.50, 0.96);

      routines.add(
        BehavioralRoutinePattern(
          mode: entry.key.$1,
          typicalHour: roundedMin ~/ 60,
          typicalMinute: roundedMin % 60,
          occurrences: list.length,
          weekdayOnly: weekdayCount == list.length && list.length >= 2,
          confidence: conf,
        ),
      );
    }

    routines.sort((a, b) {
      final occCmp = b.occurrences.compareTo(a.occurrences);
      if (occCmp != 0) return occCmp;
      return b.confidence.compareTo(a.confidence);
    });
    return routines.take(6).toList();
  }

  /// Generates a realistic 5-day weekday morning-to-evening routine dataset
  /// so evaluators can immediately test pre-movement prediction (e.g., 9:00 AM Walking Mode).
  static List<ContextEvaluation> buildMorningCommuteDemoHistory({
    DateTime? anchorNow,
  }) {
    final now = anchorNow ?? DateTime(2026, 12, 4, 8, 52);
    final samples = <ContextEvaluation>[];
    var idCounter = 1;

    // Create 5 prior weekday routine traces ending before `now`.
    var daysBack = 1;
    var generatedDays = 0;
    while (generatedDays < 5) {
      final day = now.subtract(Duration(days: daysBack));
      daysBack++;
      if (day.weekday > 5) continue;
      generatedDays++;

      samples.addAll([
        ContextEvaluation(
          id: 'demo_hist_${idCounter++}',
          timestamp: DateTime(day.year, day.month, day.day, 8, 35),
          compositeMode: CompositeContextMode.quietFocus,
          atomicContexts: const {
            AtomicContext.stationary,
            AtomicContext.quietEnvironment,
            AtomicContext.connectedToWifi,
          },
          confidence: 0.91,
          engineType: ClassificationEngineType.mlLite,
          explanation: 'Pre-commute stationary routine at home',
          matchedRuleNames: const ['Quiet Environment Focus Rule'],
          batteryLevel: 88,
        ),
        ContextEvaluation(
          id: 'demo_hist_${idCounter++}',
          timestamp: DateTime(day.year, day.month, day.day, 9, 0),
          compositeMode: CompositeContextMode.walking,
          atomicContexts: const {
            AtomicContext.walking,
            AtomicContext.mobileDataMode,
          },
          confidence: 0.93,
          engineType: ClassificationEngineType.mlLite,
          explanation: 'Morning walk to college',
          matchedRuleNames: const ['Walking Activity Rule'],
          batteryLevel: 84,
        ),
        ContextEvaluation(
          id: 'demo_hist_${idCounter++}',
          timestamp: DateTime(day.year, day.month, day.day, 10, 15),
          compositeMode: CompositeContextMode.meeting,
          atomicContexts: const {
            AtomicContext.stationary,
            AtomicContext.quietEnvironment,
          },
          confidence: 0.90,
          engineType: ClassificationEngineType.mlLite,
          explanation: 'Morning lecture / class session',
          matchedRuleNames: const ['Meeting & Etiquette Rule'],
          batteryLevel: 76,
        ),
        ContextEvaluation(
          id: 'demo_hist_${idCounter++}',
          timestamp: DateTime(day.year, day.month, day.day, 17, 30),
          compositeMode: CompositeContextMode.walking,
          atomicContexts: const {
            AtomicContext.walking,
            AtomicContext.gpsActive,
          },
          confidence: 0.89,
          engineType: ClassificationEngineType.mlLite,
          explanation: 'Evening walk back from campus',
          matchedRuleNames: const ['Walking Activity Rule'],
          batteryLevel: 44,
        ),
        ContextEvaluation(
          id: 'demo_hist_${idCounter++}',
          timestamp: DateTime(day.year, day.month, day.day, 21, 30),
          compositeMode: CompositeContextMode.highPerformance,
          atomicContexts: const {
            AtomicContext.stationary,
            AtomicContext.charging,
            AtomicContext.connectedToWifi,
          },
          confidence: 0.94,
          engineType: ClassificationEngineType.mlLite,
          explanation: 'Night charging on WiFi',
          matchedRuleNames: const ['Plugged & WiFi Performance Rule'],
          batteryLevel: 92,
        ),
      ]);
    }

    // Add today's pre-9:00 AM stationary context at 08:45.
    samples.add(
      ContextEvaluation(
        id: 'demo_hist_${idCounter++}',
        timestamp: DateTime(now.year, now.month, now.day, 8, 45),
        compositeMode: CompositeContextMode.quietFocus,
        atomicContexts: const {
          AtomicContext.stationary,
          AtomicContext.quietEnvironment,
          AtomicContext.connectedToWifi,
        },
        confidence: 0.92,
        engineType: ClassificationEngineType.mlLite,
        explanation: 'Stationary before morning commute',
        matchedRuleNames: const ['Quiet Environment Focus Rule'],
        batteryLevel: 89,
      ),
    );

    return samples;
  }

  List<double> _extractFeatures({
    required DateTime targetTime,
    required CompositeContextMode? prevMode,
    required int batteryLevel,
    required bool isCharging,
    required bool gpsEnabled,
  }) {
    final minutes = targetTime.hour * 60 + targetTime.minute;
    final angle1 = 2.0 * math.pi * minutes / 1440.0;
    final angle2 = 4.0 * math.pi * minutes / 1440.0;
    final angle3 = 6.0 * math.pi * minutes / 1440.0;
    final dayAngle = 2.0 * math.pi * (targetTime.weekday - 1) / 7.0;
    final isWeekday = targetTime.weekday <= 5 ? 1.0 : 0.0;

    final features = <double>[
      math.sin(angle1),
      math.cos(angle1),
      math.sin(angle2),
      math.cos(angle2),
      math.sin(angle3),
      math.cos(angle3),
      math.sin(dayAngle),
      math.cos(dayAngle),
      isWeekday,
    ];

    for (final mode in _modes) {
      features.add(prevMode == mode ? 1.0 : 0.0);
    }

    features.addAll([
      (batteryLevel.clamp(0, 100)) / 100.0,
      isCharging ? 1.0 : 0.0,
      gpsEnabled ? 1.0 : 0.0,
      1.0, // bias
    ]);

    return features;
  }

  List<double> _computeLogits(List<double> x) {
    final logits = List<double>.filled(_modes.length, 0.0);
    for (var k = 0; k < _modes.length; k++) {
      var sum = 0.0;
      final row = _weights[k];
      for (var j = 0; j < _featureDim; j++) {
        sum += row[j] * x[j];
      }
      logits[k] = sum;
    }
    return logits;
  }

  List<double> _temporalKernelLogScores(DateTime targetTime, DateTime now) {
    if (_sortedHistory.isEmpty) {
      return List<double>.filled(_modes.length, 0.0);
    }

    const sigmaMinutes = 22.0;
    final targetMinutes = targetTime.hour * 60 + targetTime.minute;
    final targetIsWeekday = targetTime.weekday <= 5;
    final density = List<double>.filled(_modes.length, 0.02);

    for (final log in _sortedHistory) {
      final idx = _modes.indexOf(log.compositeMode);
      if (idx < 0) continue;

      final logMinutes = log.timestamp.hour * 60 + log.timestamp.minute;
      final diff = _circularMinuteDiff(targetMinutes, logMinutes);
      final gaussian =
          math.exp(-(diff * diff) / (2.0 * sigmaMinutes * sigmaMinutes));
      final logIsWeekday = log.timestamp.weekday <= 5;
      final dayWeight = targetIsWeekday == logIsWeekday ? 1.25 : 0.65;
      final ageDays = now.difference(log.timestamp).inHours.abs() / 24.0;
      final recency = math.exp(-ageDays / 21.0);

      density[idx] += gaussian * dayWeight * recency;
    }

    final maxDensity = density.reduce(math.max);
    return density
        .map((d) => math.log((d / math.max(maxDensity, 1e-6)) + 1e-3))
        .toList();
  }

  List<double> _markovLogScores(CompositeContextMode? currentMode) {
    if (currentMode == null || !_transitionCounts.containsKey(currentMode)) {
      return List<double>.filled(_modes.length, 0.0);
    }
    final row = _transitionCounts[currentMode]!;
    final total = row.values.fold<double>(0.0, (a, b) => a + b);
    return _modes.map((m) {
      final p = (row[m] ?? 0.5) / math.max(total, 1.0);
      return math.log(p);
    }).toList();
  }

  List<double> _baselineCircadianPriors(
    DateTime targetTime, {
    required int battery,
    required bool isCharging,
  }) {
    final hour = targetTime.hour + (targetTime.minute / 60.0);
    final isWeekday = targetTime.weekday <= 5;
    final priors = List<double>.filled(_modes.length, 0.0);

    for (var k = 0; k < _modes.length; k++) {
      switch (_modes[k]) {
        case CompositeContextMode.walking:
          priors[k] = (isWeekday && hour >= 8.2 && hour <= 9.6) ||
                  (hour >= 17.0 && hour <= 18.8)
              ? 1.1
              : -0.2;
          break;
        case CompositeContextMode.collegeMode:
          priors[k] = isWeekday && hour >= 9.2 && hour <= 12.8 ? 0.65 : -0.4;
          break;
        case CompositeContextMode.meeting:
          priors[k] = isWeekday && hour >= 10.0 && hour <= 16.5 ? 0.85 : -0.3;
          break;
        case CompositeContextMode.highPerformance:
          priors[k] = isCharging || hour >= 20.5 ? 0.95 : -0.4;
          break;
        case CompositeContextMode.quietFocus:
          priors[k] = hour >= 19.0 || hour <= 8.5 ? 0.75 : 0.1;
          break;
        case CompositeContextMode.lowBatterySaver:
          priors[k] = battery < 20 && !isCharging ? 1.4 : -0.9;
          break;
        case CompositeContextMode.energySavingTravel:
          priors[k] = battery < 18 && !isCharging ? 0.7 : -1.1;
          break;
        case CompositeContextMode.travel:
          priors[k] = (hour >= 8.0 && hour <= 10.0) ||
                  (hour >= 17.0 && hour <= 19.5)
              ? 0.45
              : -0.2;
          break;
        case CompositeContextMode.normalBalanced:
          priors[k] = 0.35;
          break;
        case CompositeContextMode.manualOverride:
          priors[k] = -5.0;
          break;
      }
    }
    return priors;
  }

  DateTime _estimateTransitionTime({
    required DateTime now,
    required CompositeContextMode mode,
    required int fallbackOffsetMinutes,
  }) {
    final nowMinutes = now.hour * 60 + now.minute;
    var weightedDiffSum = 0.0;
    var weightSum = 0.0;

    for (final log in _sortedHistory) {
      if (log.compositeMode != mode) continue;
      final logMinutes = log.timestamp.hour * 60 + log.timestamp.minute;
      // Forward circular offset within next 60 minutes.
      final forwardDiff = (logMinutes - nowMinutes + 1440) % 1440;
      if (forwardDiff >= 1 && forwardDiff <= 60) {
        final w = math.exp(-math.pow(forwardDiff - 12, 2) / (2 * 18 * 18));
        weightedDiffSum += forwardDiff * w;
        weightSum += w;
      }
    }

    final offset = weightSum > 0
        ? (weightedDiffSum / weightSum).round().clamp(1, 60)
        : fallbackOffsetMinutes;
    return now.add(Duration(minutes: offset));
  }

  List<String> _buildFeatureSignals({
    required DateTime now,
    required DateTime targetTime,
    required CompositeContextMode? currentMode,
    required CompositeContextMode predictedMode,
    required BehavioralRoutinePattern? matchingRoutine,
    required int battery,
    required bool isCharging,
  }) {
    final signals = <String>[
      'Window: ${_formatClock(targetTime)}',
      targetTime.weekday <= 5 ? 'Weekday schedule' : 'Weekend schedule',
      if (currentMode != null) 'From: ${currentMode.title}',
      if (matchingRoutine != null)
        'Routine: ${matchingRoutine.occurrences}x around ${matchingRoutine.formattedTime}',
      isCharging ? 'Charging ($battery%)' : 'Battery: $battery%',
    ];
    return signals;
  }

  String _buildRationale({
    required CompositeContextMode predictedMode,
    required double confidence,
    required CompositeContextMode? currentMode,
    required DateTime targetTime,
    required BehavioralRoutinePattern? matchingRoutine,
    required int historyCount,
  }) {
    final pct = (confidence * 100).round();
    final timeStr = _formatClock(targetTime);
    if (matchingRoutine != null && historyCount >= 3) {
      final scope = matchingRoutine.weekdayOnly ? 'on weekdays' : 'in history';
      final prefix = currentMode != null && currentMode != predictedMode
          ? 'While currently in ${currentMode.title}, you '
          : 'You ';
      return '${prefix}usually switch to ${predictedMode.title} around ${matchingRoutine.formattedTime} '
          '$scope (${matchingRoutine.occurrences} logged occurrences). '
          'Predicted at $pct% confidence ahead of $timeStr.';
    }

    if (historyCount == 0) {
      return 'Using baseline circadian & telemetry priors ($pct% confidence). '
          'As ContextOS logs your daily routines, predictions personalize automatically.';
    }

    return 'Predicted transition to ${predictedMode.title} around $timeStr '
        '($pct% confidence) from $historyCount historical behavioral samples.';
  }

  List<double> _softmax(List<double> logits) {
    final maxLogit = logits.reduce(math.max);
    final exps = logits.map((z) => math.exp((z - maxLogit).clamp(-30, 30))).toList();
    final sum = exps.fold<double>(0.0, (a, b) => a + b);
    if (sum <= 0) {
      return List<double>.filled(logits.length, 1.0 / logits.length);
    }
    return exps.map((e) => e / sum).toList();
  }

  double _circularMinuteDiff(int a, int b) {
    final diff = (a - b).abs();
    return math.min(diff, 1440 - diff).toDouble();
  }

  String _formatClock(DateTime dt) {
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }
}
