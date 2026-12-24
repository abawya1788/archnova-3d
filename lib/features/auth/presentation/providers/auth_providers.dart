import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../data/repositories/mock_auth_repository.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/failures/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';

/// Swap this override for a Supabase-backed repository in Sprint 2.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  assert(AppConfig.useMockData, 'Supabase repository is not wired yet');
  return MockAuthRepository();
});

/// Single source of truth for the signed-in user.
class AuthController extends Notifier<AuthSession> {
  @override
  AuthSession build() => const AuthSession.unknown();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  /// Called once from the splash screen to restore a persisted session.
  Future<void> restoreSession() async {
    try {
      final user = await _repository.restoreSession();
      state = AuthSession(
        status: user == null ? AuthStatus.unauthenticated : AuthStatus.authenticated,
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

  /// Convenience entry point for reviewers / demos.
  Future<bool> signInAsDemo({bool asAdmin = false}) {
    return signIn(
      email: asAdmin ? 'admin@archnova.com' : 'demo@archnova.com',
      password: 'archnova123',
    );
  }

  Future<void> signOut() async {
    await _repository.signOut();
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
      state = state.copyWith(isSubmitting: false, errorMessage: failure.message);
      return false;
    } on Exception {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthSession>(AuthController.new);

/// Convenience selector for widgets that only need the current user.
final currentUserProvider = Provider((ref) => ref.watch(authControllerProvider).user);
