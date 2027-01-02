import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/failures/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';

/// Production [AuthRepository].
///
/// `supabase_flutter` keeps the session in local storage, so [restoreSession]
/// resolves synchronously from the cached session and the splash screen can
/// skip the login form on a warm start.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AppUser?> restoreSession() async {
    final Session? session = _client.auth.currentSession;
    if (session == null) return null;
    return _profileFor(session.user);
  }

  @override
  Stream<AppUser?> get authStateChanges async* {
    await for (final AuthState state in _client.auth.onAuthStateChange) {
      final User? user = state.session?.user;
      yield user == null ? null : await _profileFor(user);
    }
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final User? user = response.user;
      if (user == null) {
        throw const AuthFailure('Incorrect email or password.');
      }
      return await _profileFor(user);
    } on AuthException catch (error) {
      throw AuthFailure.fromSupabase(error);
    }
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: <String, dynamic>{
          if (fullName != null && fullName.trim().isNotEmpty)
            'full_name': fullName.trim(),
        },
      );

      final User? user = response.user;
      if (user == null) {
        throw const AuthFailure('Could not create the account. Try again.');
      }
      if (response.session == null) {
        throw const AuthFailure(
          'Account created. Confirm your email address, then sign in.',
          code: 'email_not_confirmed',
        );
      }
      return await _profileFor(user);
    } on AuthException catch (error) {
      throw AuthFailure.fromSupabase(error);
    }
  }

  @override
  Future<AppUser?> signInWithGoogle() async {
    try {
      // The browser (or the platform browser sheet) takes over from here; the
      // session arrives through `onAuthStateChange`, which the controller
      // already listens to, so nothing is returned on web.
      final bool launched = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: AppConfig.oauthRedirectUrl,
        authScreenLaunchMode: LaunchMode.externalApplication,
        scopes: 'email profile',
      );

      if (!launched) {
        throw const AuthFailure('Could not open the Google sign-in page.');
      }

      final Session? session = _client.auth.currentSession;
      if (session == null) return null;
      return await _profileFor(session.user);
    } on AuthException catch (error) {
      throw AuthFailure.fromSupabase(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on AuthException catch (error) {
      throw AuthFailure.fromSupabase(error);
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: AppConfig.oauthRedirectUrl,
      );
    } on AuthException catch (error) {
      throw AuthFailure.fromSupabase(error);
    }
  }

  /// Reads the `public.users` profile, falling back to auth metadata when the
  /// table is not reachable yet (fresh project before the migration runs).
  Future<AppUser> _profileFor(User user) async {
    try {
      final Map<String, dynamic>? row = await _client
          .from('users')
          .select('id,email,full_name,role,created_at')
          .eq('id', user.id)
          .maybeSingle();

      if (row != null) {
        return AppUser(
          id: user.id,
          email: (row['email'] as String?) ?? user.email ?? '',
          fullName: _displayName(row['full_name'] as String?, user),
          isAdmin: row['role'] == 'admin',
          createdAt: _timestamp(row['created_at'], user),
        );
      }
    } on PostgrestException catch (error) {
      debugPrint(
        '[ArchNova] profile lookup failed (${error.code}) — using auth metadata.',
      );
    } on AuthException catch (error) {
      debugPrint('[ArchNova] profile lookup failed (${error.code}).');
    }

    return AppUser(
      id: user.id,
      email: user.email ?? '',
      fullName: _displayName(null, user),
      isAdmin: false,
      createdAt: _timestamp(null, user),
    );
  }

  String _displayName(String? fromRow, User user) {
    final String? name =
        fromRow ??
        (user.userMetadata?['full_name'] as String?) ??
        (user.userMetadata?['name'] as String?);
    if (name != null && name.trim().isNotEmpty) return name.trim();

    final String local = (user.email ?? '').split('@').first;
    return local
        .replaceAll(RegExp(r'[._-]+'), ' ')
        .split(' ')
        .where((String word) => word.isNotEmpty)
        .map((String word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  DateTime _timestamp(Object? fromRow, User user) {
    if (fromRow is String) {
      final DateTime? parsed = DateTime.tryParse(fromRow);
      if (parsed != null) return parsed.toLocal();
    }
    return DateTime.tryParse(user.createdAt)?.toLocal() ?? DateTime.now();
  }
}
