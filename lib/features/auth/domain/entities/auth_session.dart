import 'package:material_ui/material_ui.dart';

import 'app_user.dart';

/// Lifecycle of the current session.
enum AuthStatus {
  /// App just started; session restore is still running (splash screen).
  unknown,
  unauthenticated,
  authenticated,
}

/// Immutable snapshot of the auth state consumed by the router and the UI.
@immutable
class AuthSession {
  const AuthSession({
    required this.status,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
  });

  const AuthSession.unknown()
      : status = AuthStatus.unknown,
        user = null,
        isSubmitting = false,
        errorMessage = null;

  const AuthSession.signedOut()
      : status = AuthStatus.unauthenticated,
        user = null,
        isSubmitting = false,
        errorMessage = null;

  final AuthStatus status;
  final AppUser? user;

  /// True while a sign-in / sign-up request is in flight.
  final bool isSubmitting;

  /// Human readable error produced by the last attempt, if any.
  final String? errorMessage;

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;
  bool get isAdmin => user?.isAdmin ?? false;

  AuthSession copyWith({
    AuthStatus? status,
    AppUser? user,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthSession(
      status: status ?? this.status,
      user: user ?? this.user,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
