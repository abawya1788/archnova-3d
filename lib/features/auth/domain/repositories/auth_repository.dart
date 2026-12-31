import '../entities/app_user.dart';

/// Contract the presentation layer depends on.
///
/// `SupabaseAuthRepository` is used whenever credentials are configured;
/// `MockAuthRepository` keeps tests and offline builds running.
abstract interface class AuthRepository {
  /// Returns the persisted user, or `null` when nobody is signed in.
  Future<AppUser?> restoreSession();

  /// Emits the persisted user on every session change (sign-in, sign-out,
  /// token refresh in another tab). Empty for the mock implementation.
  Stream<AppUser?> get authStateChanges;

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String email,
    required String password,
    String? fullName,
  });

  Future<void> signOut();
}
