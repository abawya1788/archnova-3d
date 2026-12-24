import '../entities/app_user.dart';

/// Contract the presentation layer depends on.
///
/// Sprint 1 ships [MockAuthRepository]; Sprint 2 adds a Supabase implementation
/// without changing any widget.
abstract interface class AuthRepository {
  /// Returns the persisted user, or `null` when nobody is signed in.
  Future<AppUser?> restoreSession();

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String email,
    required String password,
    String? fullName,
  });

  Future<void> signOut();
}
