import 'package:archnova_3d/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:archnova_3d/features/auth/domain/entities/auth_session.dart';
import 'package:archnova_3d/features/auth/domain/failures/auth_failure.dart';
import 'package:archnova_3d/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the mock provider signs a Google user in', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(MockAuthRepository()),
      ],
    );
    addTearDown(container.dispose);

    final bool signedIn = await container
        .read(authControllerProvider.notifier)
        .signInWithGoogle();

    expect(signedIn, isTrue);
    final AuthSession session = container.read(authControllerProvider);
    expect(session.status, AuthStatus.authenticated);
    expect(session.user?.email, contains('google'));
    expect(session.user?.fullName, isNotEmpty);
    expect(session.isSubmitting, isFalse);
  });

  test(
    'a disabled provider surfaces a message and stops the spinner',
    () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FailingOAuthRepository()),
        ],
      );
      addTearDown(container.dispose);

      final bool signedIn = await container
          .read(authControllerProvider.notifier)
          .signInWithGoogle();

      expect(signedIn, isFalse);
      final AuthSession session = container.read(authControllerProvider);
      expect(session.isSubmitting, isFalse);
      expect(session.errorMessage, contains('Google provider is disabled'));
    },
  );

  test('a web hand-off keeps the spinner off and reports no error', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(_HandOffOAuthRepository()),
      ],
    );
    addTearDown(container.dispose);

    final bool signedIn = await container
        .read(authControllerProvider.notifier)
        .signInWithGoogle();

    expect(signedIn, isFalse);
    expect(container.read(authControllerProvider).isSubmitting, isFalse);
    expect(container.read(authControllerProvider).errorMessage, isNull);
  });
}

/// Mirrors Supabase answering "provider is not enabled".
class _FailingOAuthRepository extends MockAuthRepository {
  @override
  Future<Never?> signInWithGoogle() async =>
      throw const AuthFailure('Google provider is disabled.');
}

/// Returns `null`, like a web hand-off that the browser has to finish.
class _HandOffOAuthRepository extends MockAuthRepository {
  @override
  Future<Never?> signInWithGoogle() async => null;
}
