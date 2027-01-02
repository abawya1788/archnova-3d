import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/repositories/mock_team_repository.dart';
import '../../data/repositories/supabase_team_repository.dart';
import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';
import '../../domain/repositories/team_repository.dart';
import '../../domain/team_rules.dart';

/// Sharing backend: `project_members` plus its RLS policies when the build has
/// credentials, the in-memory demo team otherwise.
final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  if (AppConfig.useMockData) return MockTeamRepository();
  return SupabaseTeamRepository(Supabase.instance.client);
});

/// Collaborators of one project, with invite / re-role / remove support.
///
/// A family keyed by project id: the team sheet and the detail page both watch
/// the same instance, so an invite shows up in both without a refetch.
class TeamController extends AsyncNotifier<List<TeamMember>> {
  TeamController(this.projectId);

  final String projectId;

  @override
  Future<List<TeamMember>> build() {
    return ref.watch(teamRepositoryProvider).members(projectId);
  }

  Future<TeamMember> invite({
    required String email,
    required ProjectRole role,
  }) async {
    final TeamRepository repository = ref.read(teamRepositoryProvider);
    final TeamMember member = await repository.invite(
      projectId: projectId,
      email: email,
      role: role,
    );
    state = AsyncData(<TeamMember>[
      ...state.value ?? const <TeamMember>[],
      member,
    ]);
    return member;
  }

  Future<void> changeRole({
    required String memberId,
    required ProjectRole role,
  }) async {
    final TeamMember updated = await ref
        .read(teamRepositoryProvider)
        .changeRole(projectId: projectId, memberId: memberId, role: role);
    state = AsyncData(<TeamMember>[
      for (final TeamMember member in state.value ?? const <TeamMember>[])
        member.id == updated.id ? updated : member,
    ]);
  }

  Future<void> remove(String memberId) async {
    await ref
        .read(teamRepositoryProvider)
        .remove(projectId: projectId, memberId: memberId);
    state = AsyncData(<TeamMember>[
      for (final TeamMember member in state.value ?? const <TeamMember>[])
        if (member.id != memberId) member,
    ]);
  }
}

final teamProvider =
    AsyncNotifierProvider.family<TeamController, List<TeamMember>, String>(
      TeamController.new,
    );

/// The signed-in account's role on one project.
///
/// Falls back to [ProjectRole.owner] while the list loads or when the address is
/// not listed: an account only sees a project because it created it.
final myProjectRoleProvider = Provider.autoDispose.family<ProjectRole, String>((
  ref,
  projectId,
) {
  final String? email = ref.watch(
    currentUserProvider.select((user) => user?.email),
  );
  final List<TeamMember> members =
      ref.watch(teamProvider(projectId)).value ?? const <TeamMember>[];
  return TeamRules.roleOf(members, email);
});
