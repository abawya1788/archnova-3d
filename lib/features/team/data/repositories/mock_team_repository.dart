import '../../../../core/config/app_config.dart';
import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';
import '../../domain/repositories/team_repository.dart';
import '../../domain/team_rules.dart';

/// In-memory [TeamRepository]: every project keeps its own member list for the
/// lifetime of the app session.
///
/// The seeds mirror the demo projects in `MockProjectRepository`, so opening
/// "Cascade Courtyard House" shows a believable team instead of an empty panel.
/// The signed-in account is never hard-coded: whatever address signs in owns
/// the projects it is not explicitly listed on, which keeps the demo usable
/// with any test account.
class MockTeamRepository implements TeamRepository {
  MockTeamRepository() : _members = _seed();

  final Map<String, List<TeamMember>> _members;

  @override
  Future<List<TeamMember>> members(String projectId) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    return List<TeamMember>.unmodifiable(
      _members[projectId] ?? const <TeamMember>[],
    );
  }

  @override
  Future<TeamMember> invite({
    required String projectId,
    required String email,
    required ProjectRole role,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    final List<TeamMember> current = _members[projectId] ?? <TeamMember>[];
    TeamRules.validateInvite(email: email, role: role, members: current);

    final TeamMember member = TeamMember(
      id: 'mem_${DateTime.now().microsecondsSinceEpoch}',
      projectId: projectId,
      email: TeamRules.normaliseEmail(email),
      role: role,
      status: MemberStatus.invited,
      invitedAt: DateTime.now(),
    );
    _members[projectId] = <TeamMember>[...current, member];
    return member;
  }

  @override
  Future<TeamMember> changeRole({
    required String projectId,
    required String memberId,
    required ProjectRole role,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    final List<TeamMember> current = _members[projectId] ?? <TeamMember>[];
    final int index = current.indexWhere(
      (TeamMember member) => member.id == memberId,
    );
    if (index < 0) throw const TeamFailure('That collaborator is gone.');

    TeamRules.validateRoleChange(
      member: current[index],
      role: role,
      members: current,
    );

    final TeamMember updated = current[index].copyWith(role: role);
    final List<TeamMember> next = <TeamMember>[...current]..[index] = updated;
    _members[projectId] = next;
    return updated;
  }

  @override
  Future<void> remove({
    required String projectId,
    required String memberId,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    final List<TeamMember> current = _members[projectId] ?? <TeamMember>[];
    final int index = current.indexWhere(
      (TeamMember member) => member.id == memberId,
    );
    if (index < 0) return;

    TeamRules.validateRemoval(current[index]);
    _members[projectId] = <TeamMember>[...current]..removeAt(index);
  }

  static Map<String, List<TeamMember>> _seed() {
    final DateTime now = DateTime.now();
    TeamMember member({
      required String id,
      required String projectId,
      required String email,
      required String name,
      required ProjectRole role,
      MemberStatus status = MemberStatus.active,
    }) {
      return TeamMember(
        id: id,
        projectId: projectId,
        email: email,
        name: name,
        role: role,
        status: status,
        invitedAt: now.subtract(const Duration(days: 12)),
      );
    }

    const String ownerEmail = 'sara@archnova.studio';

    return <String, List<TeamMember>>{
      'prj_cascade': <TeamMember>[
        member(
          id: 'mem_cascade_owner',
          projectId: 'prj_cascade',
          email: ownerEmail,
          name: 'Sara Al-Amin',
          role: ProjectRole.owner,
        ),
        member(
          id: 'mem_cascade_editor',
          projectId: 'prj_cascade',
          email: 'noor@studio.ae',
          name: 'Noor Haddad',
          role: ProjectRole.editor,
        ),
        member(
          id: 'mem_cascade_viewer',
          projectId: 'prj_cascade',
          email: 'rami@bayt.dev',
          name: 'Rami Karim',
          role: ProjectRole.viewer,
          status: MemberStatus.invited,
        ),
      ],
      'prj_olive': <TeamMember>[
        member(
          id: 'mem_olive_owner',
          projectId: 'prj_olive',
          email: ownerEmail,
          name: 'Sara Al-Amin',
          role: ProjectRole.owner,
        ),
        member(
          id: 'mem_olive_editor',
          projectId: 'prj_olive',
          email: 'youssef@olive.it',
          name: 'Youssef Farah',
          role: ProjectRole.editor,
        ),
      ],
      'prj_lakeside': <TeamMember>[
        member(
          id: 'mem_lakeside_owner',
          projectId: 'prj_lakeside',
          email: ownerEmail,
          name: 'Sara Al-Amin',
          role: ProjectRole.owner,
        ),
        member(
          id: 'mem_lakeside_viewer',
          projectId: 'prj_lakeside',
          email: 'leila@queenstown.nz',
          name: 'Leila Aziz',
          role: ProjectRole.viewer,
        ),
      ],
      'prj_terrace': <TeamMember>[
        member(
          id: 'mem_terrace_owner',
          projectId: 'prj_terrace',
          email: 'workshop@lisbon.pt',
          name: 'Lisbon Workshop',
          role: ProjectRole.owner,
        ),
        member(
          id: 'mem_terrace_editor',
          projectId: 'prj_terrace',
          email: 'ana@lisbon.pt',
          name: 'Ana Duarte',
          role: ProjectRole.editor,
        ),
      ],
    };
  }
}
