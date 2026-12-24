import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../painters/blueprint_grid_painter.dart';

/// Full-screen branded backdrop: blueprint grid + soft radial glows on top of
/// the theme background. Used by the splash and auth screens.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.child,
    this.showGrid = true,
    this.background,
  });

  final Widget child;
  final bool showGrid;
  final Gradient? background;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        gradient: background,
      ),
      child: Stack(
        children: [
          if (showGrid)
            Positioned.fill(
              child: CustomPaint(
                painter: BlueprintGridPainter(
                  lineColor: isDark ? Colors.white : AppColors.primary,
                ),
              ),
            ),
          Positioned(
            top: -160,
            right: -120,
            child: _Glow(
              color: AppColors.primary.withValues(alpha: isDark ? 0.35 : 0.16),
              size: 420,
            ),
          ),
          Positioned(
            bottom: -180,
            left: -140,
            child: _Glow(
              color: AppColors.accent.withValues(alpha: isDark ? 0.22 : 0.12),
              size: 380,
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
