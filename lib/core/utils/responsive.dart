import 'package:material_ui/material_ui.dart';

/// Coarse layout buckets used to adapt screens to phones, tablets and desktop.
enum ScreenSize { mobile, tablet, desktop }

class Responsive {
  const Responsive._();

  static const double tabletBreakpoint = 700;
  static const double desktopBreakpoint = 1080;

  /// Horizontal padding applied to page content for each bucket.
  static const double mobilePadding = 20;
  static const double tabletPadding = 32;
  static const double desktopPadding = 48;

  static ScreenSize fromWidth(double width) {
    if (width >= desktopBreakpoint) return ScreenSize.desktop;
    if (width >= tabletBreakpoint) return ScreenSize.tablet;
    return ScreenSize.mobile;
  }

  static ScreenSize of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  /// Number of columns for responsive grids.
  static int columns(
    BuildContext context, {
    int mobile = 1,
    int tablet = 2,
    int desktop = 3,
  }) {
    switch (of(context)) {
      case ScreenSize.mobile:
        return mobile;
      case ScreenSize.tablet:
        return tablet;
      case ScreenSize.desktop:
        return desktop;
    }
  }

  /// Content padding derived from the current screen bucket.
  static EdgeInsets pagePadding(BuildContext context) {
    switch (of(context)) {
      case ScreenSize.mobile:
        return const EdgeInsets.symmetric(horizontal: mobilePadding);
      case ScreenSize.tablet:
        return const EdgeInsets.symmetric(horizontal: tabletPadding);
      case ScreenSize.desktop:
        return const EdgeInsets.symmetric(horizontal: desktopPadding);
    }
  }
}

extension ResponsiveContext on BuildContext {
  ScreenSize get screenSize => Responsive.of(this);

  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;

  /// Compact for phones, roomier for larger canvases.
  double get pageGutter => isMobile ? 20 : (isTablet ? 32 : 48);

  double get maxContentWidth => 1180;

  /// Picks a value per screen bucket, falling back to the mobile value.
  T responsive<T>({required T mobile, T? tablet, required T desktop}) {
    switch (screenSize) {
      case ScreenSize.mobile:
        return mobile;
      case ScreenSize.tablet:
        return tablet ?? mobile;
      case ScreenSize.desktop:
        return desktop;
    }
  }
}
