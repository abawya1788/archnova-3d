import '../../../design/domain/building_rules.dart';
import '../../../design/domain/entities/floor_plan.dart';
import '../../domain/cost_estimator.dart';
import '../../domain/entities/layout_proposal.dart';
import '../../domain/entities/layout_request.dart';
import '../../domain/failures/assistant_failure.dart';
import '../../domain/layout_generator.dart';
import '../../domain/plan_payload_parser.dart';
import '../../domain/repositories/layout_assistant_repository.dart';
import 'layout_function_client.dart';

/// Model behind the `design-plan` Edge Function.
///
/// The OpenAI key lives in the Supabase project's function secrets, so nothing
/// secret exists on the device and no request leaves it for api.openai.com.
///
/// Three deliberate safety nets:
/// * the returned plan is validated with the same [BuildingRules] the editor
///   uses, and a plan with errors is replaced by the bundled engine rather than
///   shown as something the user cannot save;
/// * the budget is always computed locally, so the price never depends on the
///   model's arithmetic;
/// * any transport or configuration problem degrades to the offline engine
///   (see the provider), so the assistant keeps working on a plane.
class EdgeLayoutAssistant implements LayoutAssistantRepository {
  EdgeLayoutAssistant({required this.client});

  final LayoutFunctionClient client;

  @override
  String get engineLabel => 'ArchNova AI · cloud';

  @override
  bool get isDemo => false;

  @override
  Future<LayoutProposal> propose(LayoutRequest request) async {
    final Map<String, dynamic> response = await client.invoke(payload(request));
    final Object? planJson = response['plan'];

    final ParsedLayout parsed;
    try {
      parsed = PlanPayloadParser.parse(planJson);
    } on AssistantFailure {
      rethrow;
    } on Object {
      throw const AssistantFailure(
        'The plan that came back could not be read as a floor plan.',
        code: 'bad_response',
      );
    }

    final List<String> notes = <String>[
      ...request.brief.notes,
      ...parsed.notes,
    ];
    FloorPlan plan = parsed.plan;

    final List<RuleViolation> violations = BuildingRules.validate(
      plan: plan,
      land: request.land,
    );
    if (BuildingRules.errorsOf(violations).isNotEmpty) {
      final LayoutDraft fallback = LayoutGenerator.generate(
        land: request.land,
        brief: request.brief,
      );
      notes.add(
        'The model layout broke the building rules '
        '(${BuildingRules.errorsOf(violations).length} issues), so the local '
        'engine produced this plan instead.',
      );
      if (fallback.isEmpty) {
        throw const AssistantFailure(
          'The model layout did not fit this plot and no alternative could be '
          'generated.',
          code: 'bad_response',
        );
      }
      plan = fallback.plan;
      notes.addAll(fallback.notes);
    }

    return LayoutProposal(
      plan: plan,
      brief: request.brief,
      cost: CostEstimator.estimate(plan: plan, tier: request.tier),
      source: engineLabel,
      notes: notes,
    );
  }

  /// The brief and the plot, and nothing else: the prompt itself is built on the
  /// server so the client cannot rewrite it.
  static Map<String, dynamic> payload(LayoutRequest request) {
    return <String, dynamic>{
      'project': request.projectName,
      'land': <String, dynamic>{
        'area_sqm': double.parse(request.land.areaSqm.toStringAsFixed(1)),
        'width_m': request.land.widthMeters,
        'length_m': request.land.lengthMeters,
        'boundary_corners': request.land.corners
            .map(
              (point) => <double>[
                double.parse(point.x.toStringAsFixed(2)),
                double.parse(point.y.toStringAsFixed(2)),
              ],
            )
            .toList(growable: false),
      },
      'brief': request.brief.toJson(),
      'user_request': request.brief.rawPrompt,
      'material_tier': request.tier.name,
    };
  }
}
