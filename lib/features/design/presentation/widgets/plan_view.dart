import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';

/// Maps plot metres to canvas pixels with a uniform scale, centred and padded.
///
/// The land is always fully visible, so the editor works the same on a phone
/// and on a wide desktop canvas without a zoom control.
class PlanView {
  PlanView({required this.corners, required this.size, this.padding = 28}) {
    final PlotBounds bounds = PlotBounds.of(corners);
    final double widthMeters = math.max(bounds.width, 1);
    final double heightMeters = math.max(bounds.height, 1);
    final double usableWidth = math.max(size.width - padding * 2, 1);
    final double usableHeight = math.max(size.height - padding * 2, 1);

    scale = math.min(usableWidth / widthMeters, usableHeight / heightMeters);

    final double drawnWidth = bounds.width * scale;
    final double drawnHeight = bounds.height * scale;
    originX = (size.width - drawnWidth) / 2 - bounds.minX * scale;
    originY = (size.height - drawnHeight) / 2 - bounds.minY * scale;
  }

  final List<PlotPoint> corners;
  final Size size;
  final double padding;

  late final double scale;
  late final double originX;
  late final double originY;

  Offset toPx(PlotPoint point) =>
      Offset(originX + point.x * scale, originY + point.y * scale);

  Offset toPxXY(double x, double y) =>
      Offset(originX + x * scale, originY + y * scale);

  double lengthToPx(double meters) => meters * scale;

  /// Canvas position back to plot metres, used by the gesture handlers.
  PlotPoint toPlot(Offset offset) => PlotPoint(
    x: (offset.dx - originX) / scale,
    y: (offset.dy - originY) / scale,
  );

  Rect rectToPx(double x, double y, double width, double height) =>
      Rect.fromLTWH(
        originX + x * scale,
        originY + y * scale,
        width * scale,
        height * scale,
      );

  Path get landPath {
    final Path path = Path();
    for (int i = 0; i < corners.length; i++) {
      final Offset point = toPx(corners[i]);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path..close();
  }

  /// True when the canvas point sits on the land, used to ignore mis-taps.
  bool containsPixel(Offset offset) => landPath.contains(offset);
}
