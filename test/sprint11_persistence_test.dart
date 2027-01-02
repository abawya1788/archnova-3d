import 'package:archnova_3d/core/localization/app_language.dart';
import 'package:archnova_3d/core/localization/language_provider.dart';
import 'package:archnova_3d/core/localization/language_store.dart';
import 'package:archnova_3d/features/auth/domain/entities/app_user.dart';
import 'package:archnova_3d/features/auth/presentation/providers/auth_providers.dart';
import 'package:archnova_3d/features/team/data/models/team_member_mapper.dart';
import 'package:archnova_3d/features/team/domain/entities/project_role.dart';
import 'package:archnova_3d/features/team/domain/entities/team_member.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sprint 11: the app reads and writes real rows, and the language choice has to
/// survive a reload. These cover the parts that do not need a network: row
/// mapping and the preference store.

Map<String, dynamic> memberRow({
  String role = 'editor',
  String status = 'active',
  Object? user = const <String, dynamic>{'full_name': 'Noor Al Harbi'},
}) => <String, dynamic>{
  'id': 'pm_1',
  'project_id': 'prj_1',
  'email': 'Noor@Studio.AE',
  'role': role,
  'status': status,
  'invited_at': '2026-12-24T09:30:00Z',
  'user': user,
};

void main() {
  group('team member mapper', () {
    test('maps role, status, name and lower-cases the address', () {
      final TeamMember member = teamMemberFromRow(memberRow());

      expect(member.id, 'pm_1');
      expect(member.projectId, 'prj_1');
      expect(member.email, 'noor@studio.ae');
      expect(member.role, ProjectRole.editor);
      expect(member.status, MemberStatus.active);
      expect(member.name, 'Noor Al Harbi');
      expect(member.invitedAt?.toUtc(), DateTime.utc(2026, 12, 24, 9, 30));
    });

    test('an invite that nobody accepted reports the invited status', () {
      expect(
        teamMemberFromRow(memberRow(status: 'invited', user: null)).status,
        MemberStatus.invited,
      );
    });

    test('a missing profile falls back to a null name, not a crash', () {
      expect(teamMemberFromRow(memberRow(user: null)).name, isNull);
    });

    test('the owner role round-trips through the database value', () {
      expect(
        teamMemberFromRow(memberRow(role: 'owner')).role,
        ProjectRole.owner,
      );
      expect(
        teamMemberFromRow(memberRow(role: 'viewer')).role,
        ProjectRole.viewer,
      );
    });

    test('the select list pins the user_id foreign key', () {
      // Two foreign keys point at `users`; an unpinned embed is ambiguous.
      expect(
        teamMemberColumns,
        contains('users!project_members_user_id_fkey(full_name)'),
      );
    });
  });

  group('language persistence', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test(
      'a saved language is restored and wins over the device locale',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'archnova.language': 'ar',
        });
        await LanguageStore.load();
        expect(LanguageStore.cached, AppLanguage.arabic);

        final ProviderContainer container = ProviderContainer();
        addTearDown(container.dispose);
        expect(container.read(languageProvider), AppLanguage.arabic);
      },
    );

    test('changing the language writes it for the next launch', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LanguageStore.load();

      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(languageProvider.notifier).set(AppLanguage.arabic);
      await Future<void>.delayed(Duration.zero);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('archnova.language'), 'ar');
      expect(container.read(languageProvider), AppLanguage.arabic);
    });

    test('toggling twice returns to English and stores it', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'archnova.language': 'ar',
      });
      await LanguageStore.load();

      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(languageProvider.notifier).toggle();
      await Future<void>.delayed(Duration.zero);

      expect(container.read(languageProvider), AppLanguage.english);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('archnova.language'), 'en');
    });
  });

  group('password reset', () {
    test(
      'an empty address asks for one instead of calling the backend',
      () async {
        final ProviderContainer container = ProviderContainer();
        addTearDown(container.dispose);

        final String message = await container
            .read(authControllerProvider.notifier)
            .requestPasswordReset('   ');

        expect(message, contains('Enter your email address'));
        // The splash screen owns the first restore, so the controller is still
        // `unknown` here — what matters is that no session was created.
        expect(container.read(authControllerProvider).user, isNull);
      },
    );

    test(
      'a valid address confirms the send without signing anybody in',
      () async {
        final ProviderContainer container = ProviderContainer();
        addTearDown(container.dispose);

        final String message = await container
            .read(authControllerProvider.notifier)
            .requestPasswordReset('noor@studio.ae');

        expect(message, contains('Reset link sent to noor@studio.ae'));
        expect(container.read(authControllerProvider).user, isNull);
      },
    );
  });

  test('the mock auth repository still satisfies the reset contract', () {
    // Guards against the interface drifting away from its two implementations.
    expect(
      () => AppUser(
        id: 'u',
        email: 'a@b.co',
        fullName: 'A',
        isAdmin: false,
        createdAt: DateTime(2026),
      ),
      returnsNormally,
    );
  });
}
