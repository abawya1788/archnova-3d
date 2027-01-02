import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../../team/presentation/providers/team_providers.dart';
import '../../../team/presentation/widgets/team_card.dart';
import '../../../team/domain/entities/project_role.dart';
import '../../domain/entities/project.dart';
import '../providers/project_providers.dart';
import '../widgets/plot_shape_preview.dart';
import '../widgets/project_card.dart' show ProjectStatusPresentation;
import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/widgets/app_text.dart';

/// Land summary for a single project, plus the gated entry point to the room
/// designer. Rooms stay locked while the boundary is missing.
class ProjectDetailPage extends ConsumerWidget {
  const ProjectDetailPage({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Project?> projectAsync = ref.watch(
      projectByIdProvider(projectId),
    );

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(RoutePaths.projects),
        ),
        title: AppText(projectAsync.value?.name ?? 'Project'),
        actions: const <Widget>[SessionActions(), SizedBox(width: 20)],
      ),
      body: SafeArea(
        top: false,
        child: projectAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace _) => _MessageView(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load this project',
            message: error.toString(),
          ),
          data: (Project? project) {
            if (project == null) {
              return const _MessageView(
                icon: Icons.search_off_outlined,
                title: 'Project not found',
                message:
                    'It may have been deleted, or it belongs to another '
                    'account.',
              );
            }
            return _ProjectDetailBody(
              project: project,
              role: ref.watch(myProjectRoleProvider(project.id)),
            );
          },
        ),
      ),
    );
  }
}

class _ProjectDetailBody extends StatelessWidget {
  const _ProjectDetailBody({required this.project, required this.role});

  final Project project;
  final ProjectRole role;

  void _openRoomDesigner(BuildContext context) {
    if (!project.canDesignRooms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: AppText(
            'Save the land boundary first to unlock room design.',
          ),
        ),
      );
      return;
    }
    context.push(RoutePaths.projectDesign(project.id));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool wide = MediaQuery.sizeOf(context).width >= 860;
    final bool canEdit = role.canEdit;

    return SingleChildScrollView(
      child: PageContainer(
        maxWidth: 980,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 20),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: <Widget>[
                AppText(project.name, style: theme.textTheme.headlineMedium),
                StatusPill(
                  label: project.status.label,
                  color: project.status.color,
                  icon: project.status.icon,
                ),
              ],
            ),
            const SizedBox(height: 6),
            AppText(
              '${project.location} · updated '
              '${Formatters.relativeTime(project.updatedAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 22),
            AppCard(
              hasShadow: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      AppText(
                        'Land boundary',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(width: 10),
                      StatusPill(
                        label: project.canDesignRooms ? 'Saved' : 'Missing',
                        color: project.canDesignRooms
                            ? AppColors.accent
                            : AppColors.danger,
                        icon: project.canDesignRooms
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: _LandFacts(project: project)),
                        const SizedBox(width: 20),
                        SizedBox(
                          width: 320,
                          child: PlotShapePreview(
                            land: project.land,
                            height: 220,
                          ),
                        ),
                      ],
                    )
                  else ...<Widget>[
                    _LandFacts(project: project),
                    const SizedBox(height: 16),
                    PlotShapePreview(land: project.land, height: 190),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              hasShadow: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppText(
                    'Design pipeline',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    'Rooms can only be added once the boundary exists, so every '
                    'wall is checked against real land.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _PipelineRow(
                    index: '01',
                    title: 'Land boundary',
                    detail:
                        '${context.tr(project.land.shapeLabel)} · '
                        '${context.tr(Formatters.area(project.land.areaSqm))}',
                    state: _PipelineState.done,
                  ),
                  _PipelineRow(
                    index: '02',
                    title: 'Layout',
                    detail: 'Entrance, garden and house placement',
                    state: _PipelineState.next,
                  ),
                  _PipelineRow(
                    index: '03',
                    title: 'Rooms',
                    detail: project.canDesignRooms
                        ? 'Walls, doors, windows and structural rules'
                        : 'Locked until the land boundary is saved',
                    state: project.canDesignRooms
                        ? _PipelineState.next
                        : _PipelineState.locked,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: project.canDesignRooms && canEdit
                          ? () => _openRoomDesigner(context)
                          : null,
                      icon: Icon(
                        project.canDesignRooms
                            ? Icons.meeting_room_outlined
                            : Icons.lock_outline,
                      ),
                      label: AppText(
                        !canEdit
                            ? 'Read-only access · ask the owner to edit'
                            : project.canDesignRooms
                            ? (project.floorPlan.isEmpty
                                  ? 'Start room design'
                                  : 'Open room designer · '
                                        '${project.floorPlan.count} rooms')
                            : 'Save the land boundary first',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  if (project.canDesignRooms && canEdit) ...<Widget>[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => context.push(
                          RoutePaths.projectAssistant(project.id),
                        ),
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: const AppText('AI layout assistant'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                  if (!project.canDesignRooms) ...<Widget>[
                    const SizedBox(height: 10),
                    AppText(
                      'This project has no stored boundary. Recreate it with '
                      'dimensions or a polygon to unlock room design.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            TeamCard(projectId: project.id, projectName: project.name),
            const SizedBox(height: 16),
            AppText(
              '${project.floorPlan.isEmpty ? project.rooms : project.floorPlan.count} '
              'rooms planned · ${Formatters.area(project.floorPlan.builtArea)} '
              'built · data source: '
              '${AppConfig.useMockData ? 'mock repository' : 'Supabase'}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

class _LandFacts extends StatelessWidget {
  const _LandFacts({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    final List<(String, String)> facts = <(String, String)>[
      ('Shape', project.land.shapeLabel),
      ('Envelope', project.land.dimensionsLabel),
      ('Area', Formatters.area(project.land.areaSqm)),
      (
        'Perimeter',
        '${Formatters.grouped(project.land.perimeterMeters, decimals: 0)} m',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final (String label, String value) in facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 92,
                  child: AppText(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                  ),
                ),
                Expanded(
                  child: AppText(
                    value,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

enum _PipelineState { done, next, locked }

class _PipelineRow extends StatelessWidget {
  const _PipelineRow({
    required this.index,
    required this.title,
    required this.detail,
    required this.state,
  });

  final String index;
  final String title;
  final String detail;
  final _PipelineState state;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = switch (state) {
      _PipelineState.done => AppColors.accent,
      _PipelineState.next => AppColors.primary,
      _PipelineState.locked => theme.colorScheme.onSurface.withValues(
        alpha: 0.35,
      ),
    };
    final IconData icon = switch (state) {
      _PipelineState.done => Icons.check_circle,
      _PipelineState.next => Icons.arrow_forward,
      _PipelineState.locked => Icons.lock_outline,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppText(
                  '$index · ${context.tr(title)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: state == _PipelineState.locked
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.55)
                        : null,
                  ),
                ),
                const SizedBox(height: 2),
                AppText(
                  detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return PageContainer(
      maxWidth: 720,
      child: Center(
        child: AppCard(
          hasShadow: true,
          child: EmptyState(
            icon: icon,
            title: title,
            message: message,
            action: FilledButton.tonal(
              onPressed: () => context.go(RoutePaths.projects),
              child: const AppText('Back to projects'),
            ),
          ),
        ),
      ),
    );
  }
}
