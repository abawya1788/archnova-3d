/// Something the assistant could not do, phrased for the user.
class AssistantFailure implements Exception {
  const AssistantFailure(this.message, {this.code});

  final String message;

  /// Stable machine code (`invalid_key`, `rate_limited`, `bad_response`, ...)
  /// so the UI can decide whether to offer the settings sheet.
  final String? code;

  bool get isAuthError => code == 'invalid_key';

  @override
  String toString() => message;
}
