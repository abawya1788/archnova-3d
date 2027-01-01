/// Anything the billing layer can refuse to do, with a message that is safe to
/// show as-is.
class BillingFailure implements Exception {
  const BillingFailure(this.message, {this.code});

  final String message;

  /// Machine-readable reason: `not_configured`, `not_authenticated`,
  /// `already_subscribed`, `network`, …
  final String? code;

  /// True when the backend simply has no Stripe keys yet, which the UI explains
  /// instead of reporting a bug.
  bool get isNotConfigured => code == 'not_configured';

  @override
  String toString() => 'BillingFailure(${code ?? 'unknown'}): $message';
}
