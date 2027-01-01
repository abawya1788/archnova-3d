import 'dart:convert';

import 'package:archnova_3d/features/assistant/data/repositories/demo_layout_assistant.dart';
import 'package:archnova_3d/features/assistant/data/repositories/openai_layout_assistant.dart';
import 'package:archnova_3d/features/assistant/domain/entities/design_brief.dart';
import 'package:archnova_3d/features/assistant/domain/entities/layout_proposal.dart';
import 'package:archnova_3d/features/assistant/domain/entities/layout_request.dart';
import 'package:archnova_3d/features/assistant/domain/failures/assistant_failure.dart';
import 'package:archnova_3d/features/design/domain/building_rules.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const LandPlot plot = LandPlot(
    shapeType: PlotShapeType.rectangle,
    areaSqm: 300,
    perimeterMeters: 70,
    widthMeters: 20,
    lengthMeters: 15,
  );

  final LayoutRequest request = LayoutRequest(
    land: plot,
    brief: DesignBrief.parse('2 bedrooms, kitchen, living room',
        landAreaSqm: plot.areaSqm),
    projectName: 'Villa',
  );

  String chatResponse(Object? content) => jsonEncode(<String, dynamic>{
        'choices': <dynamic>[
          <String, dynamic>{
            'message': <String, dynamic>{
              'content': content is String ? content : jsonEncode(content),
            },
          },
        ],
      });

  test('parses a model answer into a proposal with a local budget', () async {
    late http.Request captured;
    final OpenAiLayoutAssistant assistant = OpenAiLayoutAssistant(
      apiKey: 'sk-test',
      client: MockClient((http.Request request) async {
        captured = request;
        return http.Response(
          chatResponse(<String, dynamic>{
            'rooms': <dynamic>[
              <String, dynamic>{
                'name': 'Living',
                'kind': 'living',
                'x': 1,
                'y': 1,
                'width': 5,
                'height': 4,
                'openings': <dynamic>[
                  <String, dynamic>{
                    'kind': 'door',
                    'side': 'south',
                    'offset': 2,
                    'width': 1,
                  },
                ],
              },
              <String, dynamic>{
                'name': 'Bedroom 1',
                'kind': 'bedroom',
                'x': 6,
                'y': 1,
                'width': 4,
                'height': 4,
              },
            ],
            'notes': <dynamic>['Kept the bedrooms on the quiet side.'],
          }),
          200,
        );
      }),
    );

    final LayoutProposal proposal = await assistant.propose(request);

    expect(captured.headers['Authorization'], 'Bearer sk-test');
    expect(captured.body, contains('"model":"gpt-4o-mini"'));
    expect(captured.body, contains('response_format'));

    expect(proposal.source, 'OpenAI · gpt-4o-mini');
    expect(proposal.plan.count, 2);
    expect(proposal.cost.total, greaterThan(0));
    expect(proposal.notes, contains('Kept the bedrooms on the quiet side.'));
  });

  test('rejects an invalid key with a typed failure', () async {
    final OpenAiLayoutAssistant assistant = OpenAiLayoutAssistant(
      apiKey: 'sk-wrong',
      client: MockClient((http.Request _) async => http.Response('{}', 401)),
    );

    await expectLater(
      assistant.propose(request),
      throwsA(isA<AssistantFailure>()
          .having((AssistantFailure f) => f.code, 'code', 'invalid_key')),
    );
  });

  test('reports an unreadable answer', () async {
    final OpenAiLayoutAssistant assistant = OpenAiLayoutAssistant(
      apiKey: 'sk-test',
      client: MockClient((http.Request _) async => http.Response(
            chatResponse('this is not json'),
            200,
          )),
    );

    await expectLater(
      assistant.propose(request),
      throwsA(isA<AssistantFailure>()
          .having((AssistantFailure f) => f.code, 'code', 'bad_response')),
    );
  });

  test('replaces a rule-breaking model plan with the local engine', () async {
    final OpenAiLayoutAssistant assistant = OpenAiLayoutAssistant(
      apiKey: 'sk-test',
      client: MockClient((http.Request _) async => http.Response(
            chatResponse(<String, dynamic>{
              'rooms': <dynamic>[
                // Two rooms on top of each other, outside the plot.
                <String, dynamic>{'kind': 'living', 'width': 5, 'height': 5},
                <String, dynamic>{
                  'kind': 'bedroom',
                  'x': 2,
                  'y': 2,
                  'width': 5,
                  'height': 5,
                },
              ],
            }),
            200,
          )),
    );

    final LayoutProposal proposal = await assistant.propose(request);

    expect(
      proposal.notes.any((String note) => note.contains('local engine')),
      isTrue,
    );
    expect(
      BuildingRules.errorsOf(
        BuildingRules.validate(plan: proposal.plan, land: plot),
      ),
      isEmpty,
    );
    // The fallback still produces the full programme.
    expect(proposal.plan.count, greaterThanOrEqualTo(4));
  });

  test('the demo engine needs no key and validates clean', () async {
    const DemoLayoutAssistant demo =
        DemoLayoutAssistant(latency: Duration.zero);

    final LayoutProposal proposal = await demo.propose(request);

    expect(demo.isDemo, isTrue);
    expect(proposal.source, 'Demo engine');
    expect(
      BuildingRules.errorsOf(
        BuildingRules.validate(plan: proposal.plan, land: plot),
      ),
      isEmpty,
    );
  });

  test('the model is never called without a key', () async {
    bool called = false;
    final OpenAiLayoutAssistant assistant = OpenAiLayoutAssistant(
      apiKey: '   ',
      client: MockClient((http.Request _) async {
        called = true;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      assistant.propose(request),
      throwsA(isA<AssistantFailure>()),
    );
    expect(called, isFalse);
  });
}
