import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../projects/domain/entities/project.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/building_rules.dart';
import '../controllers/floor_plan_controller.dart';
import '../../../../shared/widgets/app_text.dart';

/// Live rule feedback plus the save action for the floor plan editor.
class RulesPanel extends StatelessWidget {
  const RulesPanel({
    super.key,
    required this.controller,
    required this.project,
    required this.saving,
    required this.onSave,
    required this.onReset,
    this.canEdit = true,
  });

  final FloorPlanController controller;
  final Project project;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onReset;

  /// Viewers see the same checks and areas but cannot save or discard.
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<RuleViolation> violations = controller.violations;
    final double coverage = project.land.areaSqm <= 0
        ? 0
        : controller.plan.builtArea / project.land.areaSqm;

    return AppCard(
      hasShadow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: AppText(
                  'Building rules',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (controller.errorCount > 0)
                StatusPill(
                  label: '${controller.errorCount} blocking',
                  color: theme.colorScheme.error,
                  icon: Icons.error_outline,
                )
              else
                StatusPill(
                  label: 'Ready',
                  color: const Color(0xFF16C7A8),
                  icon: Icons.verified_outlined,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _Metric(label: 'Rooms', value: '${controller.plan.count}'),
              _Metric(
                label: 'Site areas',
                value: '${controller.plan.zoneCount}',
              ),
              _Metric(
                label: 'Built',
                value: Formatters.area(controller.plan.builtArea),
              ),
              _Metric(label: 'Coverage', value: '${(coverage * 100).round()}%'),
              _Metric(label: 'Warnings', value: '${controller.warningCount}'),
            ],
          ),
          const SizedBox(height: 14),
          if (violations.isEmpty)
            _Hint(
              icon: Icons.check_circle_outline,
              color: const Color(0xFF16C7A8),
              message: controller.plan.isEmpty
                  ? 'Drag on the land to draw the first room.'
                  : 'No rule violations. Walls, doors and windows all check out.',
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final RuleViolation violation in violations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _Hint(
                      icon: violation.isError
                          ? Icons.error_outline
                          : Icons.warning_amber_rounded,
                      color: violation.isError
                          ? theme.colorScheme.error
                          : const Color(0xFFF5A524),
                      message: violation.message,
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 14),
          if (controller.lastMessage != null) ...<Widget>[
            AppText(
              controller.lastMessage!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (!canEdit) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.4,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.visibility_outlined, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppText(
                      'Read-only: you can inspect the plan and export it, but '
                      'only editors and the owner can save changes.',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: controller.canSave && !saving ? onSave : null,
                icon: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: AppText(
                  controller.canSave
                      ? 'Save floor plan'
                      : 'Fix blocking issues to save',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextButton.icon(
                    onPressed: controller.isDirty && !saving ? onReset : null,
                    icon: const Icon(Icons.undo, size: 18),
                    label: const AppText('Discard changes'),
                  ),
                ),
                if (controller.isDirty)
                  AppText(
                    'Unsaved',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFFF5A524),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppText(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          AppText(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.color, required this.message});

  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: AppText(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
            ),
          ),
        ),
      ],
    );
  }
}
