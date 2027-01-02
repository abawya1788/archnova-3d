import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_text.dart';

/// The ArchNova 3D brand lockup: squircle mark + wordmark.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.markSize = 48,
    this.showWordmark = true,
    this.axis = Axis.horizontal,
    this.textColor,
    this.subtitle,
    this.subtitleColor,
  });

  final double markSize;
  final bool showWordmark;
  final Axis axis;
  final Color? textColor;
  final String? subtitle;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color wordmarkColor = textColor ?? textTheme.titleLarge!.color!;

    final Widget mark = SvgPicture.asset(
      'assets/svg/archnova_logo.svg',
      width: markSize,
      height: markSize,
      semanticsLabel: '${AppConfig.appName} logo',
    );

    if (!showWordmark) return mark;

    final Widget text = Column(
      crossAxisAlignment: axis == Axis.horizontal
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        RichText(
          textAlign: axis == Axis.horizontal
              ? TextAlign.start
              : TextAlign.center,
          text: TextSpan(
            style: textTheme.titleLarge?.copyWith(
              color: wordmarkColor,
              fontSize: markSize * 0.46,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
            children: const [
              TextSpan(text: 'ArchNova'),
              TextSpan(
                text: ' 3D',
                style: TextStyle(color: AppColors.accent),
              ),
            ],
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          AppText(
            subtitle!,
            style: textTheme.labelMedium?.copyWith(
              color: subtitleColor ?? wordmarkColor.withValues(alpha: 0.6),
              letterSpacing: 0.4,
            ),
          ),
        ],
      ],
    );

    if (axis == Axis.horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          SizedBox(width: markSize * 0.32),
          // FittedBox protects the lockup from tight rails and text scaling.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: text,
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(height: markSize * 0.32),
        text,
      ],
    );
  }
}
