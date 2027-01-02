import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../projects/domain/entities/project.dart';
import '../../../projects/domain/failures/project_failure.dart';
import '../../../projects/presentation/providers/project_providers.dart';
import '../../../team/domain/entities/project_role.dart';
import '../../../team/presentation/providers/team_providers.dart';
import '../../../export/data/plan_export_service.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../domain/entities/floor_plan.dart';
import '../../domain/entities/room.dart';
import '../controllers/floor_plan_controller.dart';
import '../widgets/dxf_import_sheet.dart';
import '../widgets/floor_plan_canvas.dart';
import '../widgets/floor_plan_painter.dart' show roomKindColor;
import '../widgets/rules_panel.dart';
import '../../domain/entities/site_zone.dart';
import '../widgets/scene_3d_view.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/widgets/app_text.dart';

/// Room designer: rooms, walls, doors, windows and outdoor areas drawn on top
/// of the land boundary saved earlier, with a 2D plan and a 3D preview.
///
/// The page never creates land; it refuses to open for projects whose boundary
/// is missing, which keeps the "land first" rule from Sprint 2 intact.
class FloorPlanPage extends ConsumerWidget {
  const FloorPlanPage({super.key, required this.projectId});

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
              : context.go(RoutePaths.projectDetail(projectId)),
        ),
        title: AppText(projectAsync.value?.name ?? 'Room designer'),
        actions: const <Widget>[SessionActions(), SizedBox(width: 20)],
      ),
      body: SafeArea(
        top: false,
        child: projectAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace _) => _Centered(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load this project',
            message: error.toString(),
          ),
          data: (Project? project) {
            if (project == null) {
              return const _Centered(
                icon: Icons.search_off_outlined,
                title: 'Project not found',
                message:
                    'It may have been deleted, or it belongs to another '
                    'account.',
              );
            }
            if (!project.land.isValid) {
              return _Centered(
                icon: Icons.lock_outline,
                title: 'Land boundary required',
                message:
                    'Rooms are only drawn on a saved boundary. Recreate '
                    'the project with its land dimensions or polygon first.',
                action: FilledButton.tonal(
                  onPressed: () =>
                      context.go(RoutePaths.projectDetail(project.id)),
                  child: const AppText('Back to project'),
                ),
              );
            }
            return FloorPlanWorkspace(
              project: project,
              role: ref.watch(myProjectRoleProvider(project.id)),
              onSave: (FloorPlan plan) async {
                final Project updated = await ref
                    .read(projectRepositoryProvider)
                    .saveFloorPlan(projectId: project.id, plan: plan);
                ref
                    .read(projectsControllerProvider.notifier)
                    .replaceProject(updated);
                return updated;
              },
            );
          },
        ),
      ),
    );
  }
}

/// The editor itself, free of providers so it can be driven directly in tests.
///
/// [onSave] receives the draft plan and returns the project as the backend
/// stored it; the workspace then marks the draft clean.
class FloorPlanWorkspace extends StatefulWidget {
  const FloorPlanWorkspace({
    super.key,
    required this.project,
    required this.onSave,
    this.role = ProjectRole.owner,
    this.exporter = const PrintingPlanExportService(),
  });

  final Project project;
  final Future<Project> Function(FloorPlan plan) onSave;

  /// Only editors and the owner may change the plan; viewers get the same
  /// canvas, checks and exports, with every mutating control disabled.
  final ProjectRole role;

  /// Injected so widget tests can capture the sheet instead of opening a
  /// platform share dialog.
  final PlanExportService exporter;

  @override
  State<FloorPlanWorkspace> createState() => _FloorPlanWorkspaceState();
}

class _FloorPlanWorkspaceState extends State<FloorPlanWorkspace> {
  late final FloorPlanController _controller;
  bool _saving = false;
  bool _show3d = false;

  @override
  void initState() {
    super.initState();
    _controller = FloorPlanController(
      land: widget.project.land,
      savedPlan: widget.project.floorPlan,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _exportPdf() async {
    try {
      await widget.exporter.exportPdf(
        projectName: widget.project.name,
        land: widget.project.land,
        plan: _controller.plan,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('PDF ready — check your downloads')),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Could not export the plan ($error)')),
      );
    }
  }

  Future<void> _exportDxf() async {
    try {
      await widget.exporter.exportDxf(
        projectName: widget.project.name,
        land: widget.project.land,
        plan: _controller.plan,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('DXF ready — check your downloads')),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Could not export the DXF ($error)')),
      );
    }
  }

  /// Opens the DXF import sheet. Nothing is written to the backend here: the
  /// imported drawing lands in the draft and the user saves it as usual.
  Future<void> _importDxf(BuildContext context) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool? applied = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => DxfImportSheet(
        land: widget.project.land,
        onApply: _controller.loadImported,
      ),
    );
    if (!mounted || applied != true) return;
    messenger.showSnackBar(
      SnackBar(
        content: AppText(
          'Imported ${_controller.plan.count} rooms · '
          '${Formatters.area(_controller.plan.builtArea)} built. '
          'Save the plan to keep it.',
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    try {
      final Project updated = await widget.onSave(_controller.plan);

      _controller.markSaved(updated.floorPlan);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              'Saved ${updated.rooms} rooms · '
              '${Formatters.area(updated.floorPlan.builtArea)} built',
            ),
          ),
        );
      }
    } on ProjectFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? _) => _buildWorkspace(context),
    );
  }

  Widget _buildWorkspace(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool wide = MediaQuery.sizeOf(context).width >= 980;
    final bool canEdit = widget.role.canEdit;

    final Widget canvas = AppCard(
      hasShadow: true,
      padding: const EdgeInsets.all(10),
      child: SizedBox(
        height: wide ? double.infinity : 360,
        child: _show3d
            ? Scene3DView(
                key: const ValueKey<String>('scene-3d'),
                controller: _controller,
              )
            : FloorPlanCanvas(
                key: const ValueKey<String>('plan-canvas'),
                controller: _controller,
                enabled: canEdit,
              ),
      ),
    );

    final Widget viewSwitch = _ViewSwitch(
      show3d: _show3d,
      onChanged: (bool value) => setState(() => _show3d = value),
    );

    final Widget toolbarRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: canEdit
              ? _PlanToolbar(controller: _controller)
              : _ReadOnlyToolbar(role: widget.role),
        ),
        const SizedBox(width: 10),
        viewSwitch,
      ],
    );

    final Widget panel = RulesPanel(
      controller: _controller,
      project: widget.project,
      saving: _saving,
      onSave: _save,
      onReset: _controller.reset,
      canEdit: canEdit,
    );

    final Widget header = _PlanHeader(
      project: widget.project,
      controller: _controller,
      onExportPdf: _exportPdf,
      onExportDxf: _exportDxf,
      onImportDxf: canEdit ? () => _importDxf(context) : null,
      canEdit: canEdit,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: wide
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                header,
                const SizedBox(height: 12),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            toolbarRow,
                            const SizedBox(height: 10),
                            Expanded(child: canvas),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 350,
                        child: SingleChildScrollView(child: panel),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  header,
                  const SizedBox(height: 12),
                  toolbarRow,
                  const SizedBox(height: 10),
                  canvas,
                  const SizedBox(height: 12),
                  panel,
                  const SizedBox(height: 8),
                  AppText(
                    'Wall thickness ${BuildingDefaults.wallThicknessM} m · '
                    'areas are gross internal measurements',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _PlanHeader extends StatelessWidget {
  const _PlanHeader({
    required this.project,
    required this.controller,
    required this.onExportPdf,
    required this.onExportDxf,
    required this.onImportDxf,
    required this.canEdit,
  });

  final Project project;
  final FloorPlanController controller;
  final VoidCallback onExportPdf;
  final VoidCallback onExportDxf;

  /// Null for viewers: importing would silently change the draft.
  final VoidCallback? onImportDxf;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AppText('Room designer', style: theme.textTheme.titleLarge),
              const SizedBox(height: 2),
              AppText(
                '${context.tr(project.land.shapeLabel)} · '
                '${Formatters.area(project.land.areaSqm)} land · '
                'drag to draw, tap to select',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (canEdit) ...<Widget>[
          Tooltip(
            message: 'Ask the AI assistant for a layout',
            child: IconButton.outlined(
              onPressed: () =>
                  context.push(RoutePaths.projectAssistant(project.id)),
              icon: const Icon(Icons.auto_awesome),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Tooltip(
          message: 'Export this plan as a PDF',
          child: IconButton.outlined(
            key: const ValueKey<String>('export-pdf'),
            onPressed: controller.plan.isEmpty ? null : onExportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Export this plan as a DXF drawing',
          child: IconButton.outlined(
            key: const ValueKey<String>('export-dxf'),
            onPressed: controller.plan.isEmpty ? null : onExportDxf,
            icon: const Icon(Icons.architecture_outlined),
          ),
        ),
        if (canEdit) ...<Widget>[
          const SizedBox(width: 8),
          Tooltip(
            message: 'Import a DXF drawing',
            child: IconButton.outlined(
              key: const ValueKey<String>('import-dxf'),
              onPressed: onImportDxf,
              icon: const Icon(Icons.upload_file_outlined),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Delete selection',
            child: IconButton.outlined(
              onPressed:
                  controller.selectedRoom == null &&
                      controller.selectedZone == null
                  ? null
                  : controller.deleteSelection,
              icon: const Icon(Icons.delete_outline),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Clear the whole plan',
            child: IconButton.outlined(
              onPressed: controller.plan.isEmpty ? null : controller.clearPlan,
              icon: const Icon(Icons.layers_clear_outlined),
            ),
          ),
        ],
      ],
    );
  }
}

/// Replaces the drawing tools for viewers: what they may do, stated plainly.
class _ReadOnlyToolbar extends StatelessWidget {
  const _ReadOnlyToolbar({required this.role});

  final ProjectRole role;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.visibility_outlined,
            size: 18,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppText(
              '${role.label} access — tap a room to inspect it. '
              'Drawing, importing and saving need editor rights.',
              key: const ValueKey<String>('read-only-toolbar'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanToolbar extends StatelessWidget {
  const _PlanToolbar({required this.controller});

  final FloorPlanController controller;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final PlanTool tool in PlanTool.values)
                ChoiceChip(
                  key: ValueKey<String>('tool-${tool.name}'),
                  label: AppText(switch (tool) {
                    PlanTool.room => 'Draw room',
                    PlanTool.door => 'Door',
                    PlanTool.window => 'Window',
                    PlanTool.zone => 'Site area',
                  }),
                  avatar: Icon(switch (tool) {
                    PlanTool.room => Icons.crop_square,
                    PlanTool.door => Icons.door_front_door_outlined,
                    PlanTool.window => Icons.window_outlined,
                    PlanTool.zone => Icons.park_outlined,
                  }, size: 16),
                  selected: controller.tool == tool,
                  onSelected: (_) => controller.setTool(tool),
                ),
              const SizedBox(width: 8),
              AppText(
                switch (controller.tool) {
                  PlanTool.room =>
                    'Drag a room to move it, a corner to resize it.',
                  PlanTool.zone =>
                    'Drag to place the entrance, garden or drive.',
                  PlanTool.door ||
                  PlanTool.window => 'Select a room, then pick a wall.',
                },
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
          if (controller.tool == PlanTool.room) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final RoomKind kind in RoomKind.values)
                  ChoiceChip(
                    key: ValueKey<String>('kind-${kind.name}'),
                    label: AppText(kind.label),
                    selected: controller.kind == kind,
                    avatar: CircleAvatar(
                      radius: 6,
                      backgroundColor: roomKindColor(kind),
                    ),
                    onSelected: (_) => controller.setKind(kind),
                  ),
              ],
            ),
          ] else if (controller.tool == PlanTool.zone) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final SiteZoneKind kind in SiteZoneKind.values)
                  ChoiceChip(
                    key: ValueKey<String>('zone-${kind.name}'),
                    label: AppText(kind.label),
                    selected: controller.zoneKind == kind,
                    avatar: CircleAvatar(
                      radius: 6,
                      backgroundColor: kind.color,
                    ),
                    onSelected: (_) => controller.setZoneKind(kind),
                  ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final WallSide side in WallSide.values)
                  ActionChip(
                    key: ValueKey<String>('wall-${side.name}'),
                    label: AppText(side.label),
                    avatar: Icon(switch (side) {
                      WallSide.north => Icons.arrow_upward,
                      WallSide.east => Icons.arrow_forward,
                      WallSide.south => Icons.arrow_downward,
                      WallSide.west => Icons.arrow_back,
                    }, size: 16),
                    onPressed: controller.selectedRoom == null
                        ? null
                        : () => controller.addOpening(side),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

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
            action:
                action ??
                FilledButton.tonal(
                  onPressed: () => context.go(RoutePaths.projects),
                  child: const AppText('Back to projects'),
                ),
          ),
        ),
      ),
    );
  }
}

/// Switches the canvas between the 2D plan and the 3D dollhouse preview.
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.show3d, required this.onChanged});

  final bool show3d;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _ViewSwitchButton(
              label: '2D',
              icon: Icons.grid_on,
              selected: !show3d,
              onTap: () => onChanged(false),
            ),
            _ViewSwitchButton(
              label: '3D',
              icon: Icons.view_in_ar_outlined,
              selected: show3d,
              onTap: () => onChanged(true),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewSwitchButton extends StatelessWidget {
  const _ViewSwitchButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 15,
              color: selected
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            AppText(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
