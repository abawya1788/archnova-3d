import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../data/repositories/mock_auth_repository.dart';
import '../../data/repositories/supabase_auth_repository.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/failures/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';

/// Backend switch: Supabase when the build carries credentials, mock otherwise.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (AppConfig.useMockData) return MockAuthRepository();
  return SupabaseAuthRepository(Supabase.instance.client);
});

/// Single source of truth for the signed-in user.
class AuthController extends Notifier<AuthSession> {
  @override
  AuthSession build() {
    final AuthRepository repository = ref.watch(authRepositoryProvider);

    // Keep the app in sync with out-of-band session changes: token refresh,
    // sign-out from another tab, or revocation on the server.
    final StreamSubscription<AppUser?> subscription = repository
        .authStateChanges
        .listen(_applyExternalChange, onError: (Object error) {});
    ref.onDispose(subscription.cancel);

    return const AuthSession.unknown();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  /// Called once from the splash screen to restore a persisted session.
  Future<void> restoreSession() async {
    try {
      final AppUser? user = await _repository.restoreSession();
      state = AuthSession(
        status: user == null
            ? AuthStatus.unauthenticated
            : AuthStatus.authenticated,
        user: user,
      );
    } on Exception {
      state = const AuthSession.signedOut();
    }
  }

  Future<bool> signIn({required String email, required String password}) {
    return _authenticate(
      () => _repository.signIn(email: email, password: password),
    );
  }

  Future<bool> signUp({
    required String email,
    required String password,
    String? fullName,
  }) {
    return _authenticate(
      () => _repository.signUp(
        email: email,
        password: password,
        fullName: fullName,
      ),
    );
  }

  /// Google OAuth.
  ///
  /// Returns `true` when the session is already established (mobile, mock), and
  /// `false` when the browser was handed off (web) or the flow failed — the
  /// caller keeps its spinner state from [AuthSession.isSubmitting] either way.
  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final AppUser? user = await _repository.signInWithGoogle();
      if (user == null) {
        // Browser hand-off: the redirect comes back through authStateChanges.
        state = state.copyWith(isSubmitting: false);
        return false;
      }
      state = AuthSession(status: AuthStatus.authenticated, user: user);
      return true;
    } on AuthFailure catch (failure) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    } on Exception {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Google sign-in is unavailable right now. Try email.',
      );
      return false;
    }
  }

  /// Convenience entry point for the demo buttons on the login screen.
  Future<bool> signInAsDemo({bool asAdmin = false}) {
    return signIn(
      email: asAdmin
          ? MockAuthRepository.adminEmail
          : MockAuthRepository.demoEmail,
      password: MockAuthRepository.demoPassword,
    );
  }

  /// Sends the reset email for [email] and reports what the user should read.
  ///
  /// No account details leak: an unknown address gets the same confirmation.
  Future<String> requestPasswordReset(String email) async {
    final String address = email.trim();
    if (address.isEmpty || !address.contains('@')) {
      return 'Enter your email address first, then tap "Forgot password?".';
    }
    try {
      await _repository.requestPasswordReset(address);
      return 'Reset link sent to $address. Check the inbox and spam folder.';
    } on AuthFailure catch (failure) {
      return failure.message;
    } on Exception {
      return 'Could not send the reset email. Please try again.';
    }
  }

  Future<void> signOut() async {
    try {
      await _repository.signOut();
    } on AuthFailure {
      // Local session is cleared regardless: the user asked to leave.
    }
    state = const AuthSession.signedOut();
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<bool> _authenticate(Future<AppUser> Function() request) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final AppUser user = await request();
      state = AuthSession(status: AuthStatus.authenticated, user: user);
      return true;
    } on AuthFailure catch (failure) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    } on Exception {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }

  void _applyExternalChange(AppUser? user) {
    // The splash screen owns the first restore; ignore events until it settles.
    if (state.status == AuthStatus.unknown) return;

    if (user == null) {
      if (state.status != AuthStatus.unauthenticated) {
        state = const AuthSession.signedOut();
      }
      return;
    }
    if (state.user?.id != user.id) {
      state = AuthSession(status: AuthStatus.authenticated, user: user);
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthSession>(
  AuthController.new,
);

/// Convenience selector for widgets that only need the current user.
final currentUserProvider = Provider(
  (ref) => ref.watch(authControllerProvider).user,
);
