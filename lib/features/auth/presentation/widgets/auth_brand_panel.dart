import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/painters/blueprint_grid_painter.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/app_text.dart';

/// Marketing panel shown next to the auth form on wide screens.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  static const List<({IconData icon, String label})> _features = [
    (icon: Icons.straighten, label: 'Measure boundaries & auto-calculate area'),
    (icon: Icons.grid_view, label: 'Lay out the house, garden and entrance'),
    (
      icon: Icons.door_sliding_outlined,
      label: 'Design rooms with structural rules',
    ),
    (icon: Icons.view_in_ar_outlined, label: 'Walk through the result in 3D'),
  ];

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: const BlueprintGridPainter(
                lineColor: Colors.white,
                step: 38,
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppLogo(
                  markSize: 52,
                  textColor: Colors.white,
                  subtitle: 'LAND PLANNING STUDIO',
                  subtitleColor: Colors.white70,
                ),
                const SizedBox(height: 56),
                AppText(
                  'Plan the land.\nDesign the rooms.\nSee it in 3D.',
                  style: textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    height: 1.16,
                    fontSize: 40,
                  ),
                ),
                const SizedBox(height: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AppText(
                    'One workspace from plot boundary to walkthrough — on web, '
                    'mobile and desktop.',
                    style: textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                for (final feature in _features) ...[
                  _FeatureRow(icon: feature.icon, label: feature.label),
                  const SizedBox(height: 16),
                ],
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: AppText(
                    'Sprint 10 · Arabic UI, admin demo, custom sides',
                    style: textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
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

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: AppText(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Colors.white.withValues(alpha: 0.92)),
          ),
        ),
      ],
    );
  }
}
