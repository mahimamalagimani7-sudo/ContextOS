import '../entities/adaptive_policy.dart';
import '../entities/detected_context.dart';
import '../repositories/context_repositories.dart';

/// Matches the highest-priority enabled policy for the detected context and applies it.
class ApplyPolicyUseCase {
  const ApplyPolicyUseCase(this._policyRepository);

  final PolicyRepository _policyRepository;

  Future<PolicyExecutionResult?> call(ContextEvaluation evaluation) async {
    final preloaded = _policyRepository.preloadedPolicy;
    if (preloaded != null &&
        preloaded.isEnabled &&
        preloaded.targetMode == evaluation.compositeMode) {
      _policyRepository.clearPreloadedPolicy();
      return _policyRepository.applyPolicy(preloaded);
    }

    final policies = await _policyRepository.getPolicies();
    final matching = policies
        .where((p) => p.isEnabled && p.targetMode == evaluation.compositeMode)
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));

    final selected = matching.isNotEmpty
        ? matching.first
        : policies.where((p) => p.isEnabled).cast<AdaptivePolicy?>().firstWhere(
              (p) => p?.targetMode == CompositeContextMode.normalBalanced,
              orElse: () => null,
            );

    if (selected == null) return null;
    return _policyRepository.applyPolicy(selected);
  }
}
