import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';
import '../../../../shared/widgets/app_text.dart';

/// Colour per role, so the badge and the avatar agree everywhere.
Color roleColor(ProjectRole role) => switch (role) {
  ProjectRole.owner => AppColors.primary,
  ProjectRole.editor => AppColors.accent,
  ProjectRole.viewer => AppColors.violet,
};

/// Round initials of a collaborator, tinted by their role.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({super.key, required this.member, this.radius = 18});

  final TeamMember member;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final Color colour = roleColor(member.role);
    return CircleAvatar(
      radius: radius,
      backgroundColor: colour.withValues(alpha: 0.16),
      child: AppText(
        member.initials,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: colour, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Small "Owner / Editor / Viewer" badge.
class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.role, this.pending = false});

  final ProjectRole role;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final Color colour = roleColor(role);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            pending ? Icons.schedule_outlined : _icon(role),
            size: 12,
            color: colour,
          ),
          const SizedBox(width: 5),
          AppText(
            pending ? 'Invited · ${role.label}' : role.label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: colour, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  static IconData _icon(ProjectRole role) => switch (role) {
    ProjectRole.owner => Icons.workspace_premium_outlined,
    ProjectRole.editor => Icons.edit_outlined,
    ProjectRole.viewer => Icons.visibility_outlined,
  };
}
