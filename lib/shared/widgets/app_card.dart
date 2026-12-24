import 'package:material_ui/material_ui.dart';

/// Surface container used across the app.
///
/// One widget keeps radius, border and padding consistent, and it supports an
/// optional tap target + gradient for feature tiles.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.gradient,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 20,
    this.hasShadow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;
  final bool hasShadow;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double radius = borderRadius;

    final BoxDecoration decoration = BoxDecoration(
      color: gradient == null ? (backgroundColor ?? scheme.surface) : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? scheme.outline),
      boxShadow: hasShadow
          ? [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.35 : 0.06,
                ),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ]
          : null,
    );

    final Widget content = Padding(padding: padding, child: child);

    if (onTap == null) {
      return Container(decoration: decoration, child: content);
    }

    return Container(
      decoration: decoration,
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}
