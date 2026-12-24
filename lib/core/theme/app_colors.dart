import 'package:material_ui/material_ui.dart';

/// Brand palette and gradients shared by both themes.
///
/// The palette is intentionally small: one blueprint blue, one teal accent and
/// a warm amber used only for subscription / upgrade surfaces.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF2F6BFF);
  static const Color primaryDeep = Color(0xFF1B47C4);
  static const Color violet = Color(0xFF7A5CFF);
  static const Color accent = Color(0xFF16C7A8);
  static const Color amber = Color(0xFFF5A524);
  static const Color danger = Color(0xFFEF5B5B);

  static const Color darkBackground = Color(0xFF070C16);
  static const Color darkSurface = Color(0xFF101827);
  static const Color darkSurfaceHigh = Color(0xFF162136);
  static const Color darkOutline = Color(0xFF22314C);

  static const Color lightBackground = Color(0xFFF3F6FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEAF0FA);
  static const Color lightOutline = Color(0xFFD9E3F2);

  /// Backdrop used by splash and auth screens.
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDeep, primary, violet],
  );

  /// Accent gradient for primary CTAs.
  static const LinearGradient ctaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF3C7BFF), Color(0xFF6E5BFF)],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, Color(0xFF2FD6C4)],
  );
}
