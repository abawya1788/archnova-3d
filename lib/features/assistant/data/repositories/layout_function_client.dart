import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/failures/assistant_failure.dart';

/// One call to the layout Edge Function.
///
/// The seam exists so the assistant can be tested without a running project:
/// tests pass a fake that returns a canned plan (or throws), and the repository
/// logic — parsing, rule checking, costing — runs for real.
abstract interface class LayoutFunctionClient {
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> body);
}

/// Calls `POST /functions/v1/design-plan` on the project.
///
/// The user's access token travels in the `Authorization` header that
/// `functions.invoke` adds automatically, so the function always knows who is
/// asking. No OpenAI key is involved on this side.
class SupabaseLayoutFunctionClient implements LayoutFunctionClient {
  SupabaseLayoutFunctionClient({this.functionName = 'design-plan'});

  final String functionName;

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> body) async {
    final FunctionResponse response;
    try {
      response = await Supabase.instance.client.functions.invoke(
        functionName,
        body: body,
      );
    } on FunctionException catch (error) {
      throw _failureFor(error);
    } on Object catch (error) {
      throw AssistantFailure(
        'Could not reach the AI service ($error). The bundled engine still '
        'works offline.',
        code: 'network',
      );
    }

    final Object? data = response.data;
    if (data is! Map) {
      throw const AssistantFailure(
        'The AI service answered with something unexpected.',
        code: 'bad_response',
      );
    }
    return data.cast<String, dynamic>();
  }

  /// Maps the function's status/code onto a message the user can act on.
  AssistantFailure _failureFor(FunctionException error) {
    final Map<String, dynamic> details = switch (error.details) {
      final Map<Object?, Object?> map => map.cast<String, dynamic>(),
      _ => <String, dynamic>{},
    };
    final Object? code = details['code'];
    final Object? message = details['error'];

    if (code == 'unauthorized' || error.status == 401) {
      return const AssistantFailure(
        'Sign in again to use the AI assistant.',
        code: 'unauthorized',
      );
    }
    if (code == 'rate_limited' || error.status == 429) {
      return const AssistantFailure(
        'The assistant is busy right now. Try again in a moment.',
        code: 'rate_limited',
      );
    }
    if (error.status == 404) {
      return const AssistantFailure(
        'The AI service is not deployed on this project yet.',
        code: 'not_deployed',
      );
    }
    if (code == 'engine_unavailable' || error.status == 503) {
      return const AssistantFailure(
        'The AI engine is not configured for this workspace.',
        code: 'engine_unavailable',
      );
    }
    if (message is String && message.trim().isNotEmpty) {
      return AssistantFailure(message.trim(), code: '${code ?? 'http_error'}');
    }
    return AssistantFailure(
      'The AI service failed (${error.status}). The bundled engine still works.',
      code: 'http_error',
    );
  }
}
