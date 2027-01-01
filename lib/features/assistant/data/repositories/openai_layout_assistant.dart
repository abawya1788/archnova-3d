import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../design/domain/building_rules.dart';
import '../../../design/domain/entities/floor_plan.dart';
import '../../domain/cost_estimator.dart';
import '../../domain/entities/layout_proposal.dart';
import '../../domain/entities/layout_request.dart';
import '../../domain/failures/assistant_failure.dart';
import '../../domain/layout_generator.dart';
import '../../domain/plan_payload_parser.dart';
import '../../domain/repositories/layout_assistant_repository.dart';
import '../openai_prompt.dart';

/// Real model behind an OpenAI key the user pastes in the app.
///
/// Two deliberate safety nets:
/// * the returned plan is validated with the same [BuildingRules] the editor
///   uses, and a plan with errors is replaced by the local engine rather than
///   shown as something the user cannot save;
/// * the budget is always computed locally, so the price never depends on the
///   model's arithmetic.
///
/// The key never leaves this class: no logging, no persistence, no error text
/// that echoes it back.
class OpenAiLayoutAssistant implements LayoutAssistantRepository {
  OpenAiLayoutAssistant({
    required this.apiKey,
    this.model = 'gpt-4o-mini',
    this.endpoint = 'https://api.openai.com/v1/chat/completions',
    this.timeout = const Duration(seconds: 60),
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiKey;
  final String model;
  final String endpoint;
  final Duration timeout;
  final http.Client _client;

  @override
  String get engineLabel => 'OpenAI · $model';

  @override
  bool get isDemo => false;

  @override
  Future<LayoutProposal> propose(LayoutRequest request) async {
    if (apiKey.trim().isEmpty) {
      throw const AssistantFailure(
        'Add an OpenAI key first, or switch back to the demo engine.',
        code: 'invalid_key',
      );
    }

    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Authorization': 'Bearer ${apiKey.trim()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'model': model,
              'temperature': 0.3,
              'response_format': <String, String>{'type': 'json_object'},
              'messages': OpenAiPrompt.messages(request),
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const AssistantFailure(
        'OpenAI did not answer in time. Try again, or use the demo engine.',
        code: 'timeout',
      );
    } on Object catch (error) {
      throw AssistantFailure(
        'Could not reach OpenAI ($error). Check the connection, or use the '
        'demo engine.',
        code: 'network',
      );
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const AssistantFailure(
        'OpenAI rejected the key. Check it in the assistant settings.',
        code: 'invalid_key',
      );
    }
    if (response.statusCode == 429) {
      throw const AssistantFailure(
        'OpenAI rate limit reached. Wait a moment and try again.',
        code: 'rate_limited',
      );
    }
    if (response.statusCode >= 500) {
      throw const AssistantFailure(
        'OpenAI is unavailable right now. The demo engine still works.',
        code: 'unavailable',
      );
    }
    if (response.statusCode != 200) {
      throw AssistantFailure(
        'OpenAI returned HTTP ${response.statusCode}.',
        code: 'http_error',
      );
    }

    final ParsedLayout parsed;
    try {
      parsed = PlanPayloadParser.parse(_content(response.body));
    } on AssistantFailure {
      rethrow;
    } on Object {
      throw const AssistantFailure(
        'The model answer could not be read as a floor plan.',
        code: 'bad_response',
      );
    }

    final List<String> notes = <String>[...request.brief.notes, ...parsed.notes];
    FloorPlan plan = parsed.plan;

    final List<RuleViolation> violations =
        BuildingRules.validate(plan: plan, land: request.land);
    if (BuildingRules.errorsOf(violations).isNotEmpty) {
      final LayoutDraft fallback =
          LayoutGenerator.generate(land: request.land, brief: request.brief);
      notes.add('The model layout broke the building rules '
          '(${BuildingRules.errorsOf(violations).length} issues), so the local '
          'engine produced this plan instead.');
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

  /// Pulls `choices[0].message.content` and decodes the JSON object in it.
  Object? _content(String body) {
    final Object? decoded = jsonDecode(body);
    if (decoded is! Map) return null;
    final Object? choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) return null;
    final Object? first = choices.first;
    if (first is! Map) return null;
    final Object? message = first['message'];
    if (message is! Map) return null;
    final Object? content = message['content'];
    if (content is String) return jsonDecode(content);
    return null;
  }
}
