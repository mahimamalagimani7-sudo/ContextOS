import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/adaptive_policy.dart';
import '../../domain/repositories/context_repositories.dart';
import '../providers/di_providers.dart';

final policyViewModelProvider =
    StateNotifierProvider<PolicyViewModel, AsyncValue<List<AdaptivePolicy>>>(
  (ref) => PolicyViewModel(ref.watch(policyRepositoryProvider)),
);

/// MVVM ViewModel handling adaptive policy CRUD and activation toggles.
class PolicyViewModel extends StateNotifier<AsyncValue<List<AdaptivePolicy>>> {
  PolicyViewModel(this._repository) : super(const AsyncValue.loading()) {
    loadPolicies();
  }

  final PolicyRepository _repository;

  Future<void> loadPolicies() async {
    try {
      final policies = await _repository.getPolicies();
      state = AsyncValue.data(policies);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> togglePolicy(AdaptivePolicy policy, bool enabled) async {
    final updated = policy.copyWith(
      isEnabled: enabled,
      updatedAt: DateTime.now(),
    );
    await _repository.upsertPolicy(updated);
    await loadPolicies();
  }

  Future<void> savePolicy(AdaptivePolicy policy) async {
    await _repository.upsertPolicy(policy.copyWith(updatedAt: DateTime.now()));
    await loadPolicies();
  }

  Future<void> deletePolicy(String id) async {
    await _repository.deletePolicy(id);
    await loadPolicies();
  }
}
