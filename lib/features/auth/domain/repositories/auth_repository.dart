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

  /// Starts the Google OAuth flow.
  ///
  /// On the web the browser leaves for Google and comes back with a session, so
  /// the returned future resolves only when the provider is configured to
  /// complete in-app (mobile, or a popup build). Callers must treat a `null`
  /// result as "handed off to the browser".
  Future<AppUser?> signInWithGoogle();

  Future<void> signOut();

  /// Sends the password-reset email.
  ///
  /// Supabase answers 200 even for an unknown address, so the UI shows the same
  /// confirmation either way and never reveals whether an account exists.
  Future<void> requestPasswordReset(String email);
}
