import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../domain/entities/adaptive_policy.dart';
import '../../domain/entities/detected_context.dart';

/// Optional Firebase integration that syncs context transitions and policies
/// when google-services.json is configured, and gracefully degrades offline otherwise.
class FirebaseSyncService {
  bool _initialized = false;
  String? _statusMessage;

  bool get isAvailable => _initialized;
  String get statusLabel =>
      _initialized ? 'Connected (Firestore + Auth)' : (_statusMessage ?? 'Local-Only Mode');

  Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _initialized = true;
      _statusMessage = 'Connected';
    } catch (_) {
      // Missing google-services.json or network unavailable: operate offline cleanly
      _initialized = false;
      _statusMessage = 'Offline / Firebase config pending';
    }
  }

  Future<void> uploadContextEvaluation(ContextEvaluation evaluation) async {
    if (!_initialized) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('context_logs')
          .doc(evaluation.id)
          .set({
        ...evaluation.toMap(),
        'atomic_list': evaluation.atomicContexts.map((e) => e.name).toList(),
        'synced_at': FieldValue.serverTimestamp(),
      });

      await FirebaseAnalytics.instance.logEvent(
        name: 'context_detected',
        parameters: {
          'mode': evaluation.compositeMode.name,
          'engine': evaluation.engineType.name,
          'confidence': evaluation.confidence,
          'battery_level': evaluation.batteryLevel,
        },
      );
    } catch (_) {
      // Keep local execution uninterrupted on transient cloud failures
    }
  }

  Future<void> uploadPolicyChange(AdaptivePolicy policy) async {
    if (!_initialized) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('policies')
          .doc(policy.id)
          .set(policy.toMap());
    } catch (_) {}
  }
}
