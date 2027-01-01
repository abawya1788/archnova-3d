import '../../../../core/config/app_config.dart';
import '../../domain/cost_estimator.dart';
import '../../domain/entities/layout_proposal.dart';
import '../../domain/entities/layout_request.dart';
import '../../domain/failures/assistant_failure.dart';
import '../../domain/layout_generator.dart';
import '../../domain/repositories/layout_assistant_repository.dart';

/// Offline engine used for the demo mode and for every build without an
/// OpenAI key.
///
/// It runs [LayoutGenerator] locally, so the app is fully usable with no
/// network and no credentials — which is also what makes the widget tests
/// deterministic.
class DemoLayoutAssistant implements LayoutAssistantRepository {
  const DemoLayoutAssistant({this.latency = AppConfig.mockLatency});

  final Duration latency;

  @override
  String get engineLabel => 'Demo engine';

  @override
  bool get isDemo => true;

  @override
  Future<LayoutProposal> propose(LayoutRequest request) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);

    final LayoutDraft draft = LayoutGenerator.generate(
      land: request.land,
      brief: request.brief,
    );

    if (draft.isEmpty) {
      throw AssistantFailure(
        draft.notes.isEmpty
            ? 'The assistant could not fit these rooms on this plot.'
            : draft.notes.last,
        code: 'empty_layout',
      );
    }

    return LayoutProposal(
      plan: draft.plan,
      brief: draft.brief,
      cost: CostEstimator.estimate(plan: draft.plan, tier: request.tier),
      source: engineLabel,
      notes: draft.notes,
    );
  }
}
