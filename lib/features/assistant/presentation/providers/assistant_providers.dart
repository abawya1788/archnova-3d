import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../data/repositories/demo_layout_assistant.dart';
import '../../data/repositories/edge_layout_assistant.dart';
import '../../data/repositories/layout_function_client.dart';
import '../../domain/cost_estimator.dart';
import '../../domain/entities/design_brief.dart';
import '../../domain/entities/layout_proposal.dart';
import '../../domain/entities/layout_request.dart';
import '../../domain/repositories/layout_assistant_repository.dart';
import '../../../projects/domain/entities/land_plot.dart';

/// Model asked for by the `design-plan` Edge Function.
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

/// Engine switch: the Edge Function when the app is wired to a Supabase
/// project, the bundled engine otherwise.
///
/// Nothing secret is needed on this side — the OpenAI key is a function secret
/// on the server — so a production build simply ships with the project URL and
/// anon key like the rest of the app.
final layoutAssistantProvider = Provider<LayoutAssistantRepository>((ref) {
  if (!AppConfig.hasSupabaseCredentials) return const DemoLayoutAssistant();
  return EdgeLayoutAssistant(client: SupabaseLayoutFunctionClient());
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
    final LayoutAssistantRepository assistant = ref.read(
      layoutAssistantProvider,
    );
    state = await AsyncValue.guard(
      () => assistant.propose(
        LayoutRequest(
          land: land,
          brief: brief,
          tier: tier,
          projectName: projectName,
        ),
      ),
    );
  }

  /// Recomputes the budget for a new tier without asking the engine again.
  void reprice(MaterialTier tier) {
    final LayoutProposal? current = state.value;
    if (current == null) return;
    state = AsyncValue<LayoutProposal?>.data(
      current.copyWith(
        cost: CostEstimator.estimate(plan: current.plan, tier: tier),
      ),
    );
  }

  void clear() => state = const AsyncValue<LayoutProposal?>.data(null);
}

final assistantControllerProvider =
    AsyncNotifierProvider<AssistantController, LayoutProposal?>(
      AssistantController.new,
    );
