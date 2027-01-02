import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../design/domain/building_rules.dart';
import '../../../design/domain/entities/floor_plan.dart';
import '../../../design/domain/entities/room.dart';
import '../../../projects/domain/entities/project.dart';
import '../../../projects/domain/failures/project_failure.dart';
import '../../../projects/presentation/providers/project_providers.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../domain/cost_estimator.dart';
import '../../domain/entities/design_brief.dart';
import '../../domain/entities/layout_proposal.dart';
import '../../domain/entities/layout_request.dart';
import '../../domain/failures/assistant_failure.dart';
import '../../domain/repositories/layout_assistant_repository.dart';
import '../providers/assistant_providers.dart';
import '../widgets/assistant_settings_sheet.dart';
import '../widgets/cost_breakdown_card.dart';
import '../widgets/proposal_preview.dart';
import '../../../../shared/widgets/app_text.dart';

/// Sprint 6: describe the home in words, get a complete layout on the saved
/// boundary, review the budget, then accept it into the room designer.
///
/// The page never invents land: like the designer it refuses to open for a
/// project without a boundary.
class AiAssistantPage extends ConsumerWidget {
  const AiAssistantPage({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Project?> projectAsync = ref.watch(
      projectByIdProvider(projectId),
    );
    final bool isDemo = ref.watch(assistantIsDemoProvider);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(RoutePaths.projectDetail(projectId)),
        ),
        title: const AppText('AI layout assistant'),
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
                    'The assistant designs inside a saved boundary. '
                    'Recreate the project with its dimensions or polygon first.',
                action: FilledButton.tonal(
                  onPressed: () =>
                      context.go(RoutePaths.projectDetail(project.id)),
                  child: const AppText('Back to project'),
                ),
              );
            }

            return AssistantWorkspace(
              project: project,
              assistant: ref.watch(layoutAssistantProvider),
              isDemo: isDemo,
              hasKey: !isDemo,
              onOpenSettings: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (BuildContext _) => const AssistantSettingsSheet(),
              ),
              onApply: (FloorPlan plan) =>
                  _applyPlan(context, ref, project, plan),
            );
          },
        ),
      ),
    );
  }

  /// Saves the accepted proposal, then hands the user to the designer so they
  /// can move a wall or a door by hand. Validation runs again here: a plan the
  /// editor would refuse to save must never reach the database.
  Future<void> _applyPlan(
    BuildContext context,
    WidgetRef ref,
    Project project,
    FloorPlan plan,
  ) async {
    final List<RuleViolation> errors = BuildingRules.errorsOf(
      BuildingRules.validate(plan: plan, land: project.land),
    );
    if (errors.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(errors.first.message)));
      return;
    }

    try {
      final Project updated = await ref
          .read(projectRepositoryProvider)
          .saveFloorPlan(projectId: project.id, plan: plan);

      ref.read(projectsControllerProvider.notifier).replaceProject(updated);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText(
            'Applied ${updated.rooms} rooms · '
            '${Formatters.area(updated.floorPlan.builtArea)} built',
          ),
        ),
      );
      context.go(RoutePaths.projectDesign(project.id));
    } on ProjectFailure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(failure.message)));
    }
  }
}

/// The assistant itself, free of providers so widget tests can drive it with a
/// fake engine and a spy [onApply] — same pattern as `FloorPlanWorkspace`.
class AssistantWorkspace extends StatefulWidget {
  const AssistantWorkspace({
    super.key,
    required this.project,
    required this.assistant,
    required this.isDemo,
    required this.hasKey,
    required this.onOpenSettings,
    required this.onApply,
  });

  final Project project;
  final LayoutAssistantRepository assistant;
  final bool isDemo;
  final bool hasKey;
  final VoidCallback onOpenSettings;
  final Future<void> Function(FloorPlan plan) onApply;

  @override
  State<AssistantWorkspace> createState() => _AssistantWorkspaceState();
}

class _AssistantWorkspaceState extends State<AssistantWorkspace> {
  static const List<String> _examples = <String>[
    'فيلا ٣ غرف نوم ومطبخ',
    '3 bedroom family home with a kitchen, living room and garage',
    'Two bedrooms, a small office and a garden',
  ];

  final TextEditingController _prompt = TextEditingController();
  late DesignBrief _brief = DesignBrief.parse(
    '',
    landAreaSqm: widget.project.land.areaSqm,
  );

  MaterialTier _tier = MaterialTier.standard;
  LayoutProposal? _proposal;
  String? _error;
  bool _busy = false;
  bool _applying = false;

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  void _onPromptChanged(String value) {
    setState(() {
      _brief = DesignBrief.parse(
        value,
        landAreaSqm: widget.project.land.areaSqm,
      );
    });
  }

  void _useExample(String example) {
    _prompt.text = example;
    _onPromptChanged(example);
  }

  Future<void> _generate() async {
    final DesignBrief brief = DesignBrief.parse(
      _prompt.text,
      landAreaSqm: widget.project.land.areaSqm,
    );
    setState(() {
      _busy = true;
      _error = null;
      _brief = brief;
    });

    try {
      final LayoutProposal proposal = await widget.assistant.propose(
        LayoutRequest(
          land: widget.project.land,
          brief: brief,
          tier: _tier,
          projectName: widget.project.name,
        ),
      );
      if (!mounted) return;
      setState(() => _proposal = proposal);
    } on AssistantFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not generate a layout ($error).');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Repricing is local arithmetic: no new request, no new rooms.
  void _setTier(MaterialTier tier) {
    setState(() {
      _tier = tier;
      final LayoutProposal? current = _proposal;
      if (current != null) {
        _proposal = current.copyWith(
          cost: CostEstimator.estimate(plan: current.plan, tier: tier),
        );
      }
    });
  }

  Future<void> _apply() async {
    final LayoutProposal? proposal = _proposal;
    if (proposal == null) return;
    setState(() => _applying = true);
    try {
      await widget.onApply(proposal.plan);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return SingleChildScrollView(
      child: PageContainer(
        maxWidth: 1180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _EngineBar(
              label: widget.assistant.engineLabel,
              isDemo: widget.isDemo,
              onOpenSettings: widget.onOpenSettings,
            ),
            const SizedBox(height: 16),
            _PromptCard(
              controller: _prompt,
              brief: _brief,
              examples: _examples,
              landAreaSqm: widget.project.land.areaSqm,
              busy: _busy,
              onChanged: _onPromptChanged,
              onExample: _useExample,
              onGenerate: _generate,
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 16),
              _ErrorCard(
                message: _error!,
                onOpenSettings: widget.onOpenSettings,
              ),
            ],
            if (_proposal != null) ...<Widget>[
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool wide = constraints.maxWidth >= 940;
                  final Widget planColumn = _ProposalCard(
                    project: widget.project,
                    proposal: _proposal!,
                    busy: _busy,
                    applying: _applying,
                    onApply: _apply,
                    onRegenerate: _generate,
                    onDiscard: () => setState(() => _proposal = null),
                  );
                  final Widget costColumn = CostBreakdownCard(
                    estimate: _proposal!.cost,
                    busy: _busy,
                    onTierChanged: _setTier,
                  );

                  if (!wide) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        planColumn,
                        const SizedBox(height: 16),
                        costColumn,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 3, child: planColumn),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: costColumn),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 24),
            AppText(
              'Layouts are a starting point, not a permit drawing. Every '
              'proposal is checked by the same building rules as the editor '
              'before it can be applied.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EngineBar extends StatelessWidget {
  const _EngineBar({
    required this.label,
    required this.isDemo,
    required this.onOpenSettings,
  });

  final String label;
  final bool isDemo;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.auto_awesome, size: 18, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    AppText(
                      'Layout assistant',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    _Pill(
                      label: isDemo ? 'Demo mode' : 'Cloud engine',
                      color: isDemo ? scheme.tertiary : scheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                AppText(
                  isDemo
                      ? 'Running the bundled engine — no key, no network.'
                      : '$label reviews your brief on the server. The key never '
                            'reaches this device.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onOpenSettings,
            icon: const Icon(Icons.tune, size: 18),
            label: AppText(isDemo ? 'How it works' : 'Settings'),
          ),
        ],
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.controller,
    required this.brief,
    required this.examples,
    required this.landAreaSqm,
    required this.busy,
    required this.onChanged,
    required this.onExample,
    required this.onGenerate,
  });

  final TextEditingController controller;
  final DesignBrief brief;
  final List<String> examples;
  final double landAreaSqm;
  final bool busy;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onExample;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppText(
            'Describe the home you want',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          AppText(
            'Write it in Arabic or English. The assistant places every room '
            'inside your ${Formatters.area(landAreaSqm)} boundary.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.62),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Your request',
            hint: 'e.g. 3 bedrooms, kitchen, living room, on 300 m²',
            controller: controller,
            maxLines: 4,
            minLines: 2,
            textInputAction: TextInputAction.newline,
            onChanged: onChanged,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String example in examples)
                ActionChip(
                  label: AppText(
                    example,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: busy ? null : () => onExample(example),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppText(
                  brief.isInferred
                      ? 'No room counts detected — using a programme sized for '
                            'this plot'
                      : 'Detected programme',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 4),
                AppText(
                  brief.summary.isEmpty
                      ? '—'
                      : brief.summary.split(' · ').map(context.tr).join(' · '),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: busy
                ? 'Designing…'
                : brief.isInferred
                ? 'Suggest a layout for this plot'
                : 'Suggest layout',
            icon: Icons.auto_fix_high,
            isLoading: busy,
            onPressed: busy ? null : onGenerate,
          ),
        ],
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.project,
    required this.proposal,
    required this.busy,
    required this.applying,
    required this.onApply,
    required this.onRegenerate,
    required this.onDiscard,
  });

  final Project project;
  final LayoutProposal proposal;
  final bool busy;
  final bool applying;
  final VoidCallback onApply;
  final VoidCallback onRegenerate;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppText(
                'Proposal',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              _Pill(label: proposal.source, color: scheme.primary),
              _Pill(
                label:
                    '${proposal.roomCount} rooms · '
                    '${Formatters.area(proposal.builtAreaSqm)}',
                color: scheme.secondary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProposalPreview(
            corners: project.land.corners,
            plan: proposal.plan,
            height: 320,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final Room room in proposal.plan.rooms)
                _RoomChip(room: room),
            ],
          ),
          if (proposal.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            AppText(
              'How it was generated',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            for (final String note in proposal.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 8),
                      child: Icon(
                        Icons.circle,
                        size: 5,
                        color: scheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                    Expanded(
                      child: AppText(
                        note,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.7),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: 'Apply to plan',
            icon: Icons.check_circle_outline,
            isLoading: applying,
            onPressed: busy || applying ? null : onApply,
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: TextButton.icon(
                  onPressed: busy || applying ? null : onRegenerate,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const AppText('Regenerate'),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: applying ? null : onDiscard,
                  icon: const Icon(Icons.close, size: 18),
                  label: const AppText('Discard'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoomChip extends StatelessWidget {
  const _RoomChip({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: AppText(
        '${room.name} · ${Formatters.area(room.area)}',
        style: theme.textTheme.labelSmall,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: AppText(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onOpenSettings});

  final String message;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline, size: 18, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppText(message, style: theme.textTheme.bodyMedium),
                TextButton(
                  onPressed: onOpenSettings,
                  child: const AppText('Open assistant settings'),
                ),
              ],
            ),
          ),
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
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            AppText(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            AppText(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
