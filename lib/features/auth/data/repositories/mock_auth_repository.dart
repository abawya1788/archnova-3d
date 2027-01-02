import '../../../../core/config/app_config.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/failures/auth_failure.dart';
import '../../domain/repositories/auth_repository.dart';

/// In-memory [AuthRepository] used until Supabase is connected.
///
/// Rules:
/// * any email + a password of 6+ characters signs in;
/// * the demo accounts below are always recognised, and any address starting
///   with `admin` is granted the admin role;
/// * the session is kept in memory, so a page refresh signs the user out.
class MockAuthRepository implements AuthRepository {
  /// Ready-made account for the regular demo tour.
  static const String demoEmail = 'demo@archnova.com';

  /// Ready-made account that lands on the admin dashboard.
  static const String adminEmail = 'admin@archnova.dev';

  /// Shared password for both demo accounts.
  static const String demoPassword = 'archnova123';

  AppUser? _currentUser;

  @override
  Stream<AppUser?> get authStateChanges => const Stream<AppUser?>.empty();

  @override
  Future<AppUser?> restoreSession() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    return _currentUser;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    if (password.length < 6) {
      throw const AuthFailure('Incorrect email or password.');
    }
    return _currentUser = _buildUser(email: email);
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    String? fullName,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    if (password.length < 6) {
      throw const AuthFailure('Please choose a password with 6+ characters.');
    }
    return _currentUser = _buildUser(email: email, fullName: fullName);
  }

  @override
  Future<AppUser?> signInWithGoogle() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    // Offline builds simulate the round trip instead of leaving the app.
    return _currentUser = _buildUser(email: 'demo.google@archnova.com');
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    _currentUser = null;
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    await Future<void>.delayed(AppConfig.mockLatency);
  }

  AppUser _buildUser({required String email, String? fullName}) {
    final String normalized = email.trim().toLowerCase();
    final String displayName = (fullName?.trim().isNotEmpty ?? false)
        ? fullName!.trim()
        : _nameFromEmail(normalized);

    return AppUser(
      id: 'usr_${normalized.hashCode.toUnsigned(32)}',
      email: normalized,
      fullName: displayName,
      isAdmin: normalized.startsWith('admin') || normalized == adminEmail,
      createdAt: DateTime.now(),
    );
  }

  String _nameFromEmail(String email) {
    final String localPart = email
        .split('@')
        .first
        .replaceAll(RegExp(r'[._-]+'), ' ');
    return localPart
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }
}
