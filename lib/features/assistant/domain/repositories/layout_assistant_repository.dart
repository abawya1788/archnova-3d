import '../entities/layout_proposal.dart';
import '../entities/layout_request.dart';

/// Turns a [LayoutRequest] into a [LayoutProposal].
///
/// Two implementations exist: [DemoLayoutAssistant] (local engine, no network)
/// and [OpenAiLayoutAssistant] (real model, needs a key). The presentation layer
/// only sees this interface, so switching engines never leaks into the UI.
abstract interface class LayoutAssistantRepository {
  /// Engine name shown to the user, e.g. `Demo engine` or `OpenAI · gpt-4o-mini`.
  String get engineLabel;

  /// True for the offline engine, which the UI flags as demo output.
  bool get isDemo;

  Future<LayoutProposal> propose(LayoutRequest request);
}
