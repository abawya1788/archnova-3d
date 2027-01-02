import 'package:archnova_3d/features/assistant/data/repositories/edge_layout_assistant.dart';
import 'package:archnova_3d/features/assistant/data/repositories/layout_function_client.dart';
import 'package:archnova_3d/features/assistant/domain/cost_estimator.dart';
import 'package:archnova_3d/features/assistant/domain/entities/design_brief.dart';
import 'package:archnova_3d/features/assistant/domain/entities/layout_proposal.dart';
import 'package:archnova_3d/features/assistant/domain/entities/layout_request.dart';
import 'package:archnova_3d/features/assistant/domain/failures/assistant_failure.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for `Supabase.instance.client.functions.invoke`.
///
/// Only the transport is faked: the repository's parsing, rule checking and
/// costing all run for real, which is where the interesting behaviour is.
class FakeFunctionClient implements LayoutFunctionClient {
  FakeFunctionClient({this.response, this.error, this.onCall});

  final Map<String, dynamic>? response;
  final Object? error;
  final void Function(Map<String, dynamic> body)? onCall;

  Map<String, dynamic>? lastBody;
  int calls = 0;

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> body) async {
    calls++;
    lastBody = body;
    onCall?.call(body);
    if (error != null) throw error!;
    return response ?? <String, dynamic>{};
  }
}

void main() {
  const LandPlot plot = LandPlot(
    shapeType: PlotShapeType.rectangle,
    areaSqm: 300,
    perimeterMeters: 70,
    widthMeters: 20,
    lengthMeters: 15,
  );

  LayoutRequest requestFor([String text = '2 bedrooms, kitchen']) =>
      LayoutRequest(
        land: plot,
        brief: DesignBrief.parse(text, landAreaSqm: plot.areaSqm),
        tier: MaterialTier.standard,
        projectName: 'Villa',
      );

  /// A plan the rules accept, expressed the way the Edge Function returns it.
  Map<String, dynamic> validPlan() => <String, dynamic>{
    'rooms': <Map<String, dynamic>>[
      <String, dynamic>{
        'name': 'Living',
        'kind': 'living',
        'x': 2,
        'y': 8,
        'width': 6,
        'height': 4,
        'openings': <Map<String, dynamic>>[
          <String, dynamic>{
            'kind': 'door',
            'side': 'south',
            'offset': 2.5,
            'width': 1.0,
          },
        ],
      },
      <String, dynamic>{
        'name': 'Bedroom 1',
        'kind': 'bedroom',
        'x': 2,
        'y': 3,
        'width': 6,
        'height': 5,
      },
    ],
    'zones': <Map<String, dynamic>>[],
    'notes': <String>['Rooms face the street.'],
  };

  group('EdgeLayoutAssistant', () {
    test('sends the brief and the plot, and nothing secret', () async {
      final FakeFunctionClient client = FakeFunctionClient(
        response: <String, dynamic>{'plan': validPlan()},
      );
      await EdgeLayoutAssistant(client: client).propose(requestFor());

      final Map<String, dynamic> body = client.lastBody!;
      expect(body['project'], 'Villa');
      expect(body['material_tier'], 'standard');
      expect(body['user_request'], '2 bedrooms, kitchen');
      expect(body['brief'], isA<Map<String, dynamic>>());

      final Map<String, dynamic> land = (body['land'] as Map)
          .cast<String, dynamic>();
      expect(land['area_sqm'], 300);
      expect(land['boundary_corners'], isA<List<dynamic>>());
      expect((land['boundary_corners'] as List<dynamic>).length, 4);

      // No key, no prompt, no model: all of that lives on the server.
      expect(body.containsKey('api_key'), isFalse);
      expect(body.containsKey('messages'), isFalse);
      expect(body.keys, isNot(contains('openai')));
    });

    test('uses the plan the function returns', () async {
      final FakeFunctionClient client = FakeFunctionClient(
        response: <String, dynamic>{'plan': validPlan()},
      );
      final LayoutProposal proposal = await EdgeLayoutAssistant(client: client)
          .propose(requestFor());

      expect(proposal.source, contains('cloud'));
      expect(proposal.plan.count, 2);
      expect(
        proposal.plan.rooms.map((Room r) => r.name),
        containsAll(<String>['Living', 'Bedroom 1']),
      );
      // Notes from the model and from the brief both reach the proposal.
      expect(proposal.notes, contains('Rooms face the street.'));
      // The budget is local, computed from the plan it got back.
      expect(
        proposal.cost.total,
        CostEstimator.estimate(
          plan: proposal.plan,
          tier: MaterialTier.standard,
        ).total,
      );
    });

    test(
      'falls back to the bundled engine when the model breaks the rules',
      () async {
        final Map<String, dynamic> broken = validPlan();
        (broken['rooms'] as List<dynamic>).add(<String, dynamic>{
          'name': 'Kitchen',
          'kind': 'kitchen',
          // Sits on top of the living room: the rules must reject this.
          'x': 2,
          'y': 8,
          'width': 3,
          'height': 3,
        });

        final FakeFunctionClient client = FakeFunctionClient(
          response: <String, dynamic>{'plan': broken},
        );
        final LayoutProposal proposal = await EdgeLayoutAssistant(
          client: client,
        ).propose(requestFor());

        expect(proposal.plan.count, greaterThan(2));
        expect(
          proposal.notes.any((String note) => note.contains('building rules')),
          isTrue,
        );
        // Whatever came back, it is a plan the editor can save.
        expect(proposal.plan.rooms.every((Room r) => r.hasDoor), isTrue);
      },
    );

    test('rejects a response without a plan payload', () async {
      final FakeFunctionClient client = FakeFunctionClient(
        response: <String, dynamic>{'detail': 'nope'},
      );

      expect(
        () => EdgeLayoutAssistant(client: client).propose(requestFor()),
        throwsA(isA<AssistantFailure>()),
      );
    });

    test('surfaces transport failures instead of pretending to work', () async {
      final FakeFunctionClient client = FakeFunctionClient(
        error: const AssistantFailure(
          'The assistant is busy right now.',
          code: 'rate_limited',
        ),
      );

      await expectLater(
        EdgeLayoutAssistant(client: client).propose(requestFor()),
        throwsA(
          isA<AssistantFailure>().having(
            (AssistantFailure f) => f.code,
            'code',
            'rate_limited',
          ),
        ),
      );
    });

    test('reports itself as the cloud engine', () {
      final EdgeLayoutAssistant assistant = EdgeLayoutAssistant(
        client: FakeFunctionClient(),
      );
      expect(assistant.isDemo, isFalse);
      expect(assistant.engineLabel, contains('cloud'));
    });
  });
}
