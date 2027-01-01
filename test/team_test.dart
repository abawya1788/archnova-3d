import 'package:archnova_3d/features/auth/domain/entities/app_user.dart';
import 'package:archnova_3d/features/auth/presentation/providers/auth_providers.dart';
import 'package:archnova_3d/features/team/data/repositories/mock_team_repository.dart';
import 'package:archnova_3d/features/team/domain/entities/project_role.dart';
import 'package:archnova_3d/features/team/domain/entities/team_member.dart';
import 'package:archnova_3d/features/team/domain/team_rules.dart';
import 'package:archnova_3d/features/team/presentation/providers/team_providers.dart';
import 'package:archnova_3d/features/team/presentation/widgets/team_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Sprint 9 collaboration: sharing rules, the mock repository and the sheet
/// that applies both.

AppUser user(String email) => AppUser(
  id: 'usr_test',
  email: email,
  fullName: 'Test User',
  isAdmin: false,
  createdAt: DateTime(2026, 1, 1),
);

TeamMember member({
  String id = 'mem_1',
  String email = 'someone@studio.com',
  ProjectRole role = ProjectRole.editor,
  MemberStatus status = MemberStatus.active,
}) => TeamMember(
  id: id,
  projectId: 'prj_cascade',
  email: email,
  role: role,
  status: status,
);

void main() {
  group('sharing rules', () {
    test('email validation accepts real addresses and rejects junk', () {
      expect(TeamRules.isValidEmail('noor@studio.ae'), isTrue);
      expect(TeamRules.isValidEmail('  spaced@mail.co '), isTrue);
      expect(TeamRules.isValidEmail('noor@studio'), isFalse);
      expect(TeamRules.isValidEmail('noor studio.ae'), isFalse);
      expect(TeamRules.isValidEmail(''), isFalse);
    });

    test('a duplicate invite is refused with the address in the message', () {
      expect(
        () => TeamRules.validateInvite(
          email: '  NOOR@studio.ae ',
          role: ProjectRole.viewer,
          members: <TeamMember>[member(email: 'noor@studio.ae')],
        ),
        throwsA(
          isA<TeamFailure>().having(
            (TeamFailure failure) => failure.message,
            'message',
            contains('noor@studio.ae already has access'),
          ),
        ),
      );
    });

    test('nobody can be invited as a second owner', () {
      expect(
        () => TeamRules.validateInvite(
          email: 'new@studio.ae',
          role: ProjectRole.owner,
          members: const <TeamMember>[],
        ),
        throwsA(isA<TeamFailure>()),
      );
    });

    test('a full workspace refuses new invites', () {
      final List<TeamMember> crowd = <TeamMember>[
        for (int i = 0; i < TeamRules.maxCollaborators; i++)
          member(id: 'mem_$i', email: 'person$i@studio.com'),
      ];
      expect(
        () => TeamRules.validateInvite(
          email: 'late@studio.com',
          role: ProjectRole.viewer,
          members: crowd,
        ),
        throwsA(isA<TeamFailure>()),
      );
    });

    test('roles map to capabilities', () {
      expect(ProjectRole.owner.canEdit, isTrue);
      expect(ProjectRole.owner.canManageTeam, isTrue);
      expect(ProjectRole.editor.canEdit, isTrue);
      expect(ProjectRole.editor.canManageTeam, isFalse);
      expect(ProjectRole.viewer.canEdit, isFalse);
      expect(ProjectRole.viewer.canManageTeam, isFalse);
    });

    test('the owner cannot be removed or demoted alone', () {
      final TeamMember owner = member(
        id: 'mem_owner',
        email: 'sara@archnova.studio',
        role: ProjectRole.owner,
      );
      expect(
        () => TeamRules.validateRemoval(owner),
        throwsA(isA<TeamFailure>()),
      );

      expect(
        () => TeamRules.validateRoleChange(
          member: owner,
          role: ProjectRole.viewer,
          members: <TeamMember>[owner],
        ),
        throwsA(isA<TeamFailure>()),
      );
      expect(
        () => TeamRules.validateRoleChange(
          member: owner,
          role: ProjectRole.viewer,
          members: <TeamMember>[
            owner,
            member(
              id: 'mem_2',
              email: 'co@studio.com',
              role: ProjectRole.owner,
            ),
          ],
        ),
        returnsNormally,
      );
    });

    test('an unlisted address owns the project it is looking at', () {
      expect(
        TeamRules.roleOf(<TeamMember>[
          member(email: 'noor@studio.ae'),
        ], 'stranger@mail.com'),
        ProjectRole.owner,
      );
      expect(
        TeamRules.roleOf(<TeamMember>[
          member(email: 'noor@studio.ae', role: ProjectRole.viewer),
        ], 'NOOR@studio.ae'),
        ProjectRole.viewer,
      );
    });
  });

  group('mock repository', () {
    test('seeded teams come back per project', () async {
      final MockTeamRepository repository = MockTeamRepository();
      final List<TeamMember> cascade = await repository.members('prj_cascade');
      final List<TeamMember> terrace = await repository.members('prj_terrace');

      expect(cascade, hasLength(3));
      expect(cascade.where((TeamMember m) => m.isOwner), hasLength(1));
      expect(cascade.last.isPending, isTrue, reason: 'the viewer is invited');
      expect(terrace.first.email, 'workshop@lisbon.pt');
      expect(await repository.members('prj_unknown'), isEmpty);
    });

    test('inviting lowercases the address and marks it pending', () async {
      final MockTeamRepository repository = MockTeamRepository();
      final TeamMember invited = await repository.invite(
        projectId: 'prj_cascade',
        email: '  New.Person@Studio.COM ',
        role: ProjectRole.viewer,
      );

      expect(invited.email, 'new.person@studio.com');
      expect(invited.role, ProjectRole.viewer);
      expect(invited.isPending, isTrue);
      expect(invited.invitedAt, isNotNull);

      final List<TeamMember> after = await repository.members('prj_cascade');
      expect(after, hasLength(4));
      expect(after.map((TeamMember m) => m.id), contains(invited.id));
    });

    test('the same address cannot be invited twice', () async {
      final MockTeamRepository repository = MockTeamRepository();
      await expectLater(
        repository.invite(
          projectId: 'prj_cascade',
          email: 'noor@studio.ae',
          role: ProjectRole.viewer,
        ),
        throwsA(isA<TeamFailure>()),
      );
    });

    test('role changes and removals stick', () async {
      final MockTeamRepository repository = MockTeamRepository();
      final List<TeamMember> before = await repository.members('prj_cascade');
      final TeamMember editor = before.firstWhere(
        (TeamMember m) => m.role == ProjectRole.editor,
      );

      final TeamMember updated = await repository.changeRole(
        projectId: 'prj_cascade',
        memberId: editor.id,
        role: ProjectRole.viewer,
      );
      expect(updated.role, ProjectRole.viewer);

      await repository.remove(projectId: 'prj_cascade', memberId: editor.id);
      final List<TeamMember> after = await repository.members('prj_cascade');
      expect(after.map((TeamMember m) => m.id), isNot(contains(editor.id)));

      await expectLater(
        repository.remove(
          projectId: 'prj_cascade',
          memberId: before.firstWhere((TeamMember m) => m.isOwner).id,
        ),
        throwsA(isA<TeamFailure>()),
      );
    });
  });

  group('providers', () {
    test('the signed-in address decides the role', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          teamRepositoryProvider.overrideWithValue(MockTeamRepository()),
          currentUserProvider.overrideWithValue(user('noor@studio.ae')),
        ],
      );
      addTearDown(container.dispose);

      await container.read(teamProvider('prj_cascade').future);

      expect(
        container.read(myProjectRoleProvider('prj_cascade')),
        ProjectRole.editor,
      );
      expect(
        container.read(myProjectRoleProvider('prj_terrace')),
        ProjectRole.owner,
        reason: 'not listed on that project, so the account owns it',
      );
    });

    test('invite updates the watched team without a refetch', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          teamRepositoryProvider.overrideWithValue(MockTeamRepository()),
          currentUserProvider.overrideWithValue(user('sara@archnova.studio')),
        ],
      );
      addTearDown(container.dispose);

      await container.read(teamProvider('prj_cascade').future);
      await container
          .read(teamProvider('prj_cascade').notifier)
          .invite(email: 'new@studio.com', role: ProjectRole.viewer);

      expect(container.read(teamProvider('prj_cascade')).value, hasLength(4));
    });
  });

  group('team sheet', () {
    Widget harness() => ProviderScope(
      overrides: [
        teamRepositoryProvider.overrideWithValue(MockTeamRepository()),
        currentUserProvider.overrideWithValue(user('sara@archnova.studio')),
      ],
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const Scaffold(
          body: TeamSheet(
            projectId: 'prj_cascade',
            projectName: 'Cascade Courtyard House',
          ),
        ),
      ),
    );

    testWidgets('the owner invites an editor and sees the new row', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();

      expect(find.text('Sara Al-Amin'), findsOneWidget);
      expect(find.text('Noor Haddad'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey<String>('invite-email')),
        'new@studio.com',
      );
      await tester.tap(find.byKey(const ValueKey<String>('invite-send')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Invitation sent to new@studio.com'),
        findsOneWidget,
      );
      expect(find.text('Pending invite'), findsWidgets);
    });

    testWidgets('a duplicate invite shows the rule failure inline', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('invite-email')),
        'noor@studio.ae',
      );
      await tester.tap(find.byKey(const ValueKey<String>('invite-send')));
      await tester.pumpAndSettle();

      expect(find.textContaining('already has access'), findsOneWidget);
    });

    testWidgets('a viewer cannot invite and is told why', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teamRepositoryProvider.overrideWithValue(MockTeamRepository()),
            currentUserProvider.overrideWithValue(user('rami@bayt.dev')),
          ],
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: const Scaffold(
              body: TeamSheet(
                projectId: 'prj_cascade',
                projectName: 'Cascade Courtyard House',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('invite-email')), findsNothing);
      expect(find.textContaining('Only the owner can invite'), findsOneWidget);
    });
  });
}
