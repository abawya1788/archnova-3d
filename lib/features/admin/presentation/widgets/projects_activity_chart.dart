import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/admin_overview.dart';
import '../../../../shared/widgets/app_text.dart';

/// Grouped bar chart of projects created and sign-ups per day.
class ProjectsActivityChart extends StatelessWidget {
  const ProjectsActivityChart({super.key, required this.data});

  final List<DailyActivity> data;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    if (data.isEmpty) {
      return AppText('No activity yet', style: theme.textTheme.bodySmall);
    }

    final int maxValue = data.fold<int>(
      1,
      (int best, DailyActivity day) =>
          math.max(best, math.max(day.projects, day.signUps)),
    );
    const double chartHeight = 150;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _LegendDot(color: AppColors.primary, label: 'Projects'),
            const SizedBox(width: 16),
            const _LegendDot(color: AppColors.accent, label: 'Sign-ups'),
            const Spacer(),
            AppText(
              'last 7 days',
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: chartHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final DailyActivity day in data)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _Bar(
                              value: day.projects,
                              maxValue: maxValue,
                              maxHeight: chartHeight - 40,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 3),
                            _Bar(
                              value: day.signUps,
                              maxValue: maxValue,
                              maxHeight: chartHeight - 40,
                              color: AppColors.accent,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        AppText(
                          day.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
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

class _Bar extends StatelessWidget {
  const _Bar({
    required this.value,
    required this.maxValue,
    required this.maxHeight,
    required this.color,
  });

  final int value;
  final int maxValue;
  final double maxHeight;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double height = math
        .max(4, (value / maxValue) * maxHeight)
        .toDouble();

    return Tooltip(
      message: '$value',
      child: Container(
        width: 9,
        height: height,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        AppText(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
