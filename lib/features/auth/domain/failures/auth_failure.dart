import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

/// A recoverable, user-facing authentication error.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});

  final String message;

  /// Provider error code (e.g. `invalid_credentials`) when known.
  final String? code;

  @override
  String toString() => 'AuthFailure($code): $message';

  /// Turns Supabase auth errors into copy a person can act on.
  static AuthFailure fromSupabase(AuthException error) {
    final String message = switch (error.code) {
      'invalid_credentials' ||
      'invalid_grant' => 'Incorrect email or password.',
      'email_not_confirmed' =>
        'Confirm your email address first — check your inbox.',
      'user_already_exists' || 'email_exists' =>
        'That email is already registered. Try signing in instead.',
      'weak_password' => 'Choose a stronger password (8+ characters).',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Too many attempts. Please wait a minute and try again.',
      'signup_disabled' => 'Sign-ups are disabled for this project.',
      'email_provider_disabled' =>
        'Email sign-in is disabled for this project.',
      'validation_failed' => 'Enter a valid email address.',
      _ =>
        error.message.isNotEmpty
            ? error.message
            : 'Authentication failed. Please try again.',
    };

    return AuthFailure(message, code: error.code);
  }
}
