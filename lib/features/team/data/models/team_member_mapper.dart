import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';

/// Columns requested from PostgREST, with the invited person's display name
/// embedded from `public.users`.
///
/// The foreign key is spelled out because `project_members` points at `users`
/// twice (`user_id` and `invited_by`), and PostgREST refuses an ambiguous embed.
const String teamMemberColumns =
    'id,project_id,email,role,status,invited_at,'
    'user:users!project_members_user_id_fkey(full_name)';

/// Maps a `project_members` row (with the embedded `users` row) onto the domain
/// entity. Addresses are lower-cased because the invitation and RLS both compare
/// them case-insensitively.
TeamMember teamMemberFromRow(Map<String, dynamic> row) {
  final Object? profile = row['user'];
  final String? name = profile is Map
      ? (profile['full_name'] as String?)
      : null;
  final DateTime? invitedAt = DateTime.tryParse(
    row['invited_at'] as String? ?? '',
  )?.toLocal();

  return TeamMember(
    id: row['id'] as String,
    projectId: row['project_id'] as String,
    email: (row['email'] as String? ?? '').toLowerCase(),
    role: ProjectRole.fromDb(row['role'] as String?),
    name: name,
    status: MemberStatus.fromDb(row['status'] as String?),
    invitedAt: invitedAt,
  );
}
