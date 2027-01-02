import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';
import '../../domain/team_rules.dart';
import '../providers/team_providers.dart';
import 'role_badge.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../../../core/localization/app_localizations.dart';

/// Dialog for inviting collaborators and changing their roles.
///
/// Only the owner can invite or re-role; everybody else sees the list read-only
/// with an explanation, so a viewer never taps a button that the backend would
/// reject anyway.
class TeamSheet extends ConsumerStatefulWidget {
  const TeamSheet({
    super.key,
    required this.projectId,
    required this.projectName,
  });

  final String projectId;
  final String projectName;

  @override
  ConsumerState<TeamSheet> createState() => _TeamSheetState();
}

class _TeamSheetState extends ConsumerState<TeamSheet> {
  final TextEditingController _email = TextEditingController();
  ProjectRole _role = ProjectRole.editor;
  String? _error;
  String? _notice;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final List<TeamMember> members =
        ref.read(teamProvider(widget.projectId)).value ?? const <TeamMember>[];
    setState(() {
      _error = null;
      _notice = null;
    });
    try {
      TeamRules.validateInvite(
        email: _email.text,
        role: _role,
        members: members,
      );
    } on TeamFailure catch (failure) {
      setState(() => _error = failure.message);
      return;
    }

    setState(() => _busy = true);
    try {
      final TeamMember member = await ref
          .read(teamProvider(widget.projectId).notifier)
          .invite(email: _email.text, role: _role);
      if (!mounted) return;
      setState(() {
        _notice =
            'Invitation sent to ${member.email} as '
            '${member.role.label.toLowerCase()}.';
        _email.clear();
      });
    } on TeamFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not send the invite ($error)');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRole(TeamMember member, ProjectRole role) async {
    setState(() {
      _error = null;
      _notice = null;
    });
    try {
      await ref
          .read(teamProvider(widget.projectId).notifier)
          .changeRole(memberId: member.id, role: role);
      if (mounted) {
        setState(
          () => _notice =
              '${member.displayName} is now ${role.label.toLowerCase()}.',
        );
      }
    } on TeamFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    }
  }

  Future<void> _remove(TeamMember member) async {
    setState(() {
      _error = null;
      _notice = null;
    });
    try {
      await ref.read(teamProvider(widget.projectId).notifier).remove(member.id);
      if (mounted) {
        setState(() => _notice = '${member.displayName} was removed.');
      }
    } on TeamFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<TeamMember>> membersAsync = ref.watch(
      teamProvider(widget.projectId),
    );
    final String? email = ref.watch(
      currentUserProvider.select((user) => user?.email),
    );
    final ProjectRole myRole = TeamRules.roleOf(
      membersAsync.value ?? const <TeamMember>[],
      email,
    );
    final bool canManage = myRole.canManageTeam;
    // Under ~560 px the email field, the role picker and the buttons no longer
    // fit on one line, so the form stacks instead of clipping.
    final bool narrow = MediaQuery.sizeOf(context).width < 560;
    final bool loadingMembers = membersAsync.isLoading;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.group_add_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        AppText(
                          'Share ${widget.projectName}',
                          style: theme.textTheme.titleLarge,
                        ),
                        AppText(
                          'You are the ${myRole.label.toLowerCase()} of this '
                          'project.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (canManage) ...<Widget>[
                if (narrow) ...<Widget>[
                  TextField(
                    key: const ValueKey<String>('invite-email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    onSubmitted: (_) => _invite(),
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      hintText: 'name@studio.com',
                      prefixIcon: Icon(Icons.alternate_email, size: 18),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      _RolePicker(
                        key: const ValueKey<String>('invite-role'),
                        value: _role,
                        onChanged: (ProjectRole role) =>
                            setState(() => _role = role),
                        allowOwner: false,
                      ),
                      const Spacer(),
                      FilledButton(
                        key: const ValueKey<String>('invite-send'),
                        onPressed: _busy || loadingMembers ? null : _invite,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const AppText('Invite'),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>('invite-email'),
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          onSubmitted: (_) => _invite(),
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            hintText: 'name@studio.com',
                            prefixIcon: Icon(Icons.alternate_email, size: 18),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _RolePicker(
                        key: const ValueKey<String>('invite-role'),
                        value: _role,
                        onChanged: (ProjectRole role) =>
                            setState(() => _role = role),
                        allowOwner: false,
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        key: const ValueKey<String>('invite-send'),
                        onPressed: _busy || loadingMembers ? null : _invite,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 16,
                          ),
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const AppText('Invite'),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),
                AppText(
                  _role.description,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ] else
                _Notice(
                  icon: Icons.lock_outline,
                  colour: AppColors.violet,
                  message:
                      'Only the owner can invite people or change roles. '
                      'Ask them if this project needs another collaborator.',
                ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                _Notice(
                  icon: Icons.error_outline,
                  colour: AppColors.danger,
                  message: _error!,
                ),
              ],
              if (_notice != null) ...<Widget>[
                const SizedBox(height: 10),
                _Notice(
                  icon: Icons.check_circle_outline,
                  colour: AppColors.accent,
                  message: _notice!,
                ),
              ],
              const SizedBox(height: 20),
              AppText('People with access', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              membersAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
                error: (Object error, StackTrace _) => AppText(
                  'Could not load the team ($error)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.danger,
                  ),
                ),
                data: (List<TeamMember> members) {
                  if (members.isEmpty) {
                    return AppText(
                      'Nobody is listed yet. The first invite appears here.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: <Widget>[
                      for (final TeamMember member in members)
                        _MemberRow(
                          member: member,
                          canManage: canManage,
                          narrow: narrow,
                          onRoleChanged: (ProjectRole role) =>
                              _changeRole(member, role),
                          onRemove: () => _remove(member),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.4,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppText(
                      'What each role can do',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final ProjectRole role in ProjectRole.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            RoleBadge(role: role),
                            const SizedBox(width: 8),
                            Expanded(
                              child: AppText(
                                role.description,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.canManage,
    required this.onRoleChanged,
    required this.onRemove,
    this.narrow = false,
  });

  final TeamMember member;
  final bool canManage;
  final ValueChanged<ProjectRole> onRoleChanged;
  final VoidCallback onRemove;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final Widget identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(
          member.displayName,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        AppText(
          member.email,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    final Widget controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (member.isPending) ...<Widget>[
          AppText(
            'Pending invite',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.amber,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
        ],
        if (canManage && !member.isOwner)
          _RolePicker(
            key: ValueKey<String>('role-${member.id}'),
            value: member.role,
            onChanged: onRoleChanged,
            allowOwner: false,
            compact: true,
          )
        else
          RoleBadge(role: member.role, pending: member.isPending),
        if (canManage && !member.isOwner)
          IconButton(
            tooltip: context.tr('Remove ${member.displayName}'),
            onPressed: onRemove,
            icon: const Icon(Icons.person_remove_outlined, size: 18),
            color: AppColors.danger,
          ),
      ],
    );

    if (narrow) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                TeamAvatar(member: member),
                const SizedBox(width: 12),
                Expanded(child: identity),
              ],
            ),
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerRight, child: controls),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          TeamAvatar(member: member),
          const SizedBox(width: 12),
          Expanded(child: identity),
          const SizedBox(width: 8),
          if (member.isPending) ...<Widget>[
            AppText(
              'Pending invite',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.amber,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (canManage && !member.isOwner)
            _RolePicker(
              key: ValueKey<String>('role-${member.id}'),
              value: member.role,
              onChanged: onRoleChanged,
              allowOwner: false,
              compact: true,
            )
          else
            RoleBadge(role: member.role, pending: member.isPending),
          if (canManage && !member.isOwner) ...<Widget>[
            IconButton(
              tooltip: context.tr('Remove ${member.displayName}'),
              onPressed: onRemove,
              icon: const Icon(Icons.person_remove_outlined, size: 18),
              color: AppColors.danger,
            ),
          ],
        ],
      ),
    );
  }
}

/// Editor/viewer selector used both for new invites and for existing members.
class _RolePicker extends StatelessWidget {
  const _RolePicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.allowOwner,
    this.compact = false,
  });

  final ProjectRole value;
  final ValueChanged<ProjectRole> onChanged;
  final bool allowOwner;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<ProjectRole> roles = ProjectRole.values
        .where((ProjectRole role) => allowOwner || role != ProjectRole.owner)
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outline, width: 0.6),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<ProjectRole>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          style: theme.textTheme.labelMedium,
          onChanged: (ProjectRole? role) {
            if (role != null && role != value) onChanged(role);
          },
          items: <DropdownMenuItem<ProjectRole>>[
            for (final ProjectRole role in roles)
              DropdownMenuItem<ProjectRole>(
                value: role,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AppText(role.label),
                    if (!compact) ...<Widget>[
                      const SizedBox(width: 6),
                      Icon(_icon(role), size: 14),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static IconData _icon(ProjectRole role) => switch (role) {
    ProjectRole.owner => Icons.workspace_premium_outlined,
    ProjectRole.editor => Icons.edit_outlined,
    ProjectRole.viewer => Icons.visibility_outlined,
  };
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.colour,
    required this.message,
  });

  final IconData icon;
  final Color colour;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 15, color: colour),
          const SizedBox(width: 8),
          Expanded(
            child: AppText(
              message,
              style: theme.textTheme.labelSmall?.copyWith(color: colour),
            ),
          ),
        ],
      ),
    );
  }
}
