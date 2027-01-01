import '../entities/project_role.dart';
import '../entities/team_member.dart';

/// Contract for project sharing.
///
/// Implemented by `MockTeamRepository` today; a Supabase-backed version will
/// fill the same methods with `project_members` rows and invitation emails.
/// Every method is scoped by project, because roles are per project.
abstract interface class TeamRepository {
  Future<List<TeamMember>> members(String projectId);

  /// Sends an invitation to [email]. Rejects duplicates, the owner role and a
  /// full workspace with a `TeamFailure`.
  Future<TeamMember> invite({
    required String projectId,
    required String email,
    required ProjectRole role,
  });

  Future<TeamMember> changeRole({
    required String projectId,
    required String memberId,
    required ProjectRole role,
  });

  Future<void> remove({required String projectId, required String memberId});
}
