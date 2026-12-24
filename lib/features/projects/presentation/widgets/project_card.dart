import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/painters/blueprint_grid_painter.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/project.dart';

/// Cover gradients rotated through the mock projects.
const List<LinearGradient> _coverGradients = <LinearGradient>[
  LinearGradient(colors: [Color(0xFF2F6BFF), Color(0xFF7A5CFF)]),
  LinearGradient(colors: [Color(0xFF0E9F9F), Color(0xFF16C7A8)]),
  LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEF6C4D)]),
];

extension ProjectStatusPresentation on ProjectStatus {
  String get label => switch (this) {
        ProjectStatus.planning => 'Planning',
        ProjectStatus.inProgress => 'In progress',
        ProjectStatus.completed => 'Completed',
      };

  Color get color => switch (this) {
        ProjectStatus.planning => const Color(0xFF3C7BFF),
        ProjectStatus.inProgress => const Color(0xFFF5A524),
        ProjectStatus.completed => const Color(0xFF16C7A8),
      };

  IconData get icon => switch (this) {
        ProjectStatus.planning => Icons.edit_location_alt_outlined,
        ProjectStatus.inProgress => Icons.autorenew,
        ProjectStatus.completed => Icons.check_circle_outline,
      };
}

/// Project summary card used in the dashboard grid.
class ProjectCard extends StatelessWidget {
  const ProjectCard({super.key, required this.project, this.onTap});

  final Project project;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final LinearGradient cover = _coverGradients[
        project.paletteIndex % _coverGradients.length];

    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      hasShadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProjectCover(project: project, gradient: cover),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.place_outlined, size: 14, color: muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        project.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _MetaChip(
                      icon: Icons.square_foot,
                      label: Formatters.area(project.areaSquareMeters),
                    ),
                    const SizedBox(width: 8),
                    _MetaChip(
                      icon: Icons.meeting_room_outlined,
                      label: project.hasLayout
                          ? '${project.rooms} rooms'
                          : 'No rooms yet',
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        Formatters.relativeTime(project.updatedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            theme.textTheme.labelSmall?.copyWith(color: muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectCover extends StatelessWidget {
  const _ProjectCover({required this.project, required this.gradient});

  final Project project;
  final LinearGradient gradient;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: SizedBox(
        height: 104,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(gradient: gradient),
            ),
            CustomPaint(
              painter: const BlueprintGridPainter(
                lineColor: Colors.white,
                step: 24,
              ),
            ),
            Positioned(
              left: 16,
              bottom: 12,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Icon(
                      Icons.home_work_outlined,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${project.plotWidthMeters.toStringAsFixed(0)} × '
                    '${project.plotLengthMeters.toStringAsFixed(0)} m',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: StatusPill(
                label: project.status.label,
                color: Colors.white,
                icon: project.status.icon,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}
