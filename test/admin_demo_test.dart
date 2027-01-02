import 'package:archnova_3d/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:archnova_3d/features/auth/domain/entities/auth_session.dart';
import 'package:archnova_3d/features/auth/presentation/providers/auth_providers.dart';
import 'package:archnova_3d/features/shell/presentation/widgets/app_nav_destinations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sprint 10: the admin dashboard has to be reachable in demo mode, before
/// Supabase is wired up.
void main() {
  ProviderContainer container() {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(MockAuthRepository()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('demo accounts', () {
    test('the admin demo account signs in with the admin role', () async {
      final ProviderContainer c = container();

      final bool signedIn = await c
          .read(authControllerProvider.notifier)
          .signInAsDemo(asAdmin: true);

      expect(signedIn, isTrue);
      final AuthSession session = c.read(authControllerProvider);
      expect(session.status, AuthStatus.authenticated);
      expect(session.user?.email, MockAuthRepository.adminEmail);
      expect(session.user?.email, 'admin@archnova.dev');
      expect(session.isAdmin, isTrue);
    });

    test('the regular demo account signs in without admin rights', () async {
      final ProviderContainer c = container();

      await c.read(authControllerProvider.notifier).signInAsDemo();

      final AuthSession session = c.read(authControllerProvider);
      expect(session.user?.email, MockAuthRepository.demoEmail);
      expect(session.isAdmin, isFalse);
    });

    test('the demo admin can sign in through the normal form too', () async {
      final ProviderContainer c = container();

      final bool signedIn = await c
          .read(authControllerProvider.notifier)
          .signIn(
            email: 'admin@archnova.dev',
            password: MockAuthRepository.demoPassword,
          );

      expect(signedIn, isTrue);
      expect(c.read(authControllerProvider).isAdmin, isTrue);
    });

    test('any admin-prefixed address keeps admin rights', () async {
      final ProviderContainer c = container();

      await c
          .read(authControllerProvider.notifier)
          .signIn(email: 'admin.noor@studio.ae', password: 'archnova123');

      expect(c.read(authControllerProvider).isAdmin, isTrue);
    });
  });

  group('navigation', () {
    test('admins get the admin entry, regular users do not', () {
      expect(
        AppNavDestinations.forRole(isAdmin: true).map((AppNavItem d) => d.path),
        contains('/admin'),
      );
      expect(
        AppNavDestinations.forRole(isAdmin: false)
            .map((AppNavItem d) => d.path),
        isNot(contains('/admin')),
      );
    });
  });
}
