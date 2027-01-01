import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/demo_layout_assistant.dart';
import '../../data/repositories/openai_layout_assistant.dart';
import '../../domain/cost_estimator.dart';
import '../../domain/entities/design_brief.dart';
import '../../domain/entities/layout_proposal.dart';
import '../../domain/entities/layout_request.dart';
import '../../domain/repositories/layout_assistant_repository.dart';
import '../../../projects/domain/entities/land_plot.dart';

/// OpenAI key for the assistant, held in memory for the session only.
///
/// Deliberately not persisted: a key on disk is a key in a backup, in a log and
/// on a shared laptop. For a production build the call belongs in a Supabase
/// Edge Function (see README), and the client keeps holding nothing.
class AssistantKeyController extends Notifier<String> {
  @override
  String build() => '';

  bool get hasKey => state.trim().isNotEmpty;

  void setKey(String value) => state = value.trim();

  void clear() => state = '';
}

final assistantApiKeyProvider =
    NotifierProvider<AssistantKeyController, String>(AssistantKeyController.new);

/// Model used when a key is present.
final assistantModelProvider = Provider<String>((ref) => 'gpt-4o-mini');

/// Material tier for the budget; changing it reprices without regenerating.
class MaterialTierController extends Notifier<MaterialTier> {
  @override
  MaterialTier build() => MaterialTier.standard;

  void select(MaterialTier tier) => state = tier;
}

final materialTierProvider =
    NotifierProvider<MaterialTierController, MaterialTier>(
  MaterialTierController.new,
);

/// Engine switch: OpenAI when the user added a key, the local engine otherwise.
final layoutAssistantProvider = Provider<LayoutAssistantRepository>((ref) {
  final String key = ref.watch(assistantApiKeyProvider);
  if (key.trim().isEmpty) return const DemoLayoutAssistant();
  return OpenAiLayoutAssistant(
    apiKey: key,
    model: ref.watch(assistantModelProvider),
  );
});

/// True when the assistant runs on the bundled engine.
final assistantIsDemoProvider = Provider<bool>(
  (ref) => ref.watch(layoutAssistantProvider).isDemo,
);

/// Holds the current proposal (or the failure) for the assistant page.
class AssistantController extends AsyncNotifier<LayoutProposal?> {
  @override
  Future<LayoutProposal?> build() async => null;

  Future<void> generate({
    required LandPlot land,
    required DesignBrief brief,
    required MaterialTier tier,
    String projectName = '',
  }) async {
    state = const AsyncValue<LayoutProposal?>.loading();
    final LayoutAssistantRepository assistant =
        ref.read(layoutAssistantProvider);
    state = await AsyncValue.guard(
      () => assistant.propose(LayoutRequest(
        land: land,
        brief: brief,
        tier: tier,
        projectName: projectName,
      )),
    );
  }

  /// Recomputes the budget for a new tier without asking the engine again.
  void reprice(MaterialTier tier) {
    final LayoutProposal? current = state.value;
    if (current == null) return;
    state = AsyncValue<LayoutProposal?>.data(current.copyWith(
      cost: CostEstimator.estimate(plan: current.plan, tier: tier),
    ));
  }

  void clear() => state = const AsyncValue<LayoutProposal?>.data(null);
}

final assistantControllerProvider =
    AsyncNotifierProvider<AssistantController, LayoutProposal?>(
  AssistantController.new,
);
