import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';
import '../../domain/team_rules.dart';
import '../providers/team_providers.dart';
import 'role_badge.dart';
import 'team_sheet.dart';
import '../../../../shared/widgets/app_text.dart';

/// Project detail section summarising who can see the land and what they can
/// do, with the entry point to [TeamSheet].
class TeamCard extends ConsumerWidget {
  const TeamCard({
    super.key,
    required this.projectId,
    required this.projectName,
  });

  final String projectId;
  final String projectName;

  void _open(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) =>
          TeamSheet(projectId: projectId, projectName: projectName),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<TeamMember>> membersAsync = ref.watch(
      teamProvider(projectId),
    );
    final String? email = ref.watch(
      currentUserProvider.select((user) => user?.email),
    );
    final List<TeamMember> members = membersAsync.value ?? const <TeamMember>[];
    final ProjectRole myRole = TeamRules.roleOf(members, email);

    return AppCard(
      hasShadow: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              AppText('Team & sharing', style: theme.textTheme.titleMedium),
              const SizedBox(width: 10),
              RoleBadge(role: myRole),
              const Spacer(),
              OutlinedButton.icon(
                key: const ValueKey<String>('open-team-sheet'),
                onPressed: () => _open(context),
                icon: Icon(
                  myRole.canManageTeam
                      ? Icons.group_add_outlined
                      : Icons.groups_outlined,
                  size: 18,
                ),
                label: AppText(
                  myRole.canManageTeam ? 'Share project' : 'View the team',
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          AppText(
            myRole.canManageTeam
                ? 'Invite editors and viewers by email. Roles apply to this '
                      'project only.'
                : 'You have ${myRole.label.toLowerCase()} access: '
                      '${myRole.description.toLowerCase()}.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          membersAsync.when(
            loading: () => const LinearProgressIndicator(minHeight: 2),
            error: (Object error, StackTrace _) => AppText(
              'Could not load the team ($error)',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.danger,
              ),
            ),
            data: (List<TeamMember> list) {
              if (list.isEmpty) {
                return AppText(
                  'No collaborators yet. The project is yours alone.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                );
              }
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final TeamMember member in list)
                    _MemberChip(member: member),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MemberChip extends StatelessWidget {
  const _MemberChip({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: roleColor(member.role).withValues(alpha: 0.35),
        ),
        color: roleColor(member.role).withValues(alpha: 0.07),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TeamAvatar(member: member, radius: 14),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AppText(
                member.displayName,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              AppText(
                member.isPending ? 'Invite pending' : member.role.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: roleColor(member.role),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
