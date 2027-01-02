import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/land_plot.dart';
import '../../../../shared/widgets/app_text.dart';

/// Draws a [LandPlot] to scale on a one-metre grid.
///
/// Rectangles use their two dimensions; polygons use their stored corners, so
/// an irregular boundary is shown exactly as it was drawn.
class PlotShapePreview extends StatelessWidget {
  const PlotShapePreview({super.key, required this.land, this.height = 190});

  final LandPlot land;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    if (!land.isValid) {
      return Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: AppText(
          'No boundary yet',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _PlotShapePainter(
          land: land,
          gridColor: theme.colorScheme.onSurface.withValues(alpha: 0.10),
          fillColor: AppColors.primary.withValues(alpha: 0.16),
          strokeColor: AppColors.primary,
          vertexColor: AppColors.primary,
        ),
      ),
    );
  }
}

class _PlotShapePainter extends CustomPainter {
  const _PlotShapePainter({
    required this.land,
    required this.gridColor,
    required this.fillColor,
    required this.strokeColor,
    required this.vertexColor,
  });

  final LandPlot land;
  final Color gridColor;
  final Color fillColor;
  final Color strokeColor;
  final Color vertexColor;

  @override
  void paint(Canvas canvas, Size size) {
    final PlotBounds bounds = land.isPolygon
        ? PlotBounds.of(land.points)
        : PlotBounds(
            minX: 0,
            minY: 0,
            maxX: land.widthMeters ?? 0,
            maxY: land.lengthMeters ?? 0,
          );

    final double plotWidth = bounds.width;
    final double plotHeight = bounds.height;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    const double padding = 16;
    final double scale = math.min(
      (size.width - padding * 2) / plotWidth,
      (size.height - padding * 2) / plotHeight,
    );
    final double drawnWidth = plotWidth * scale;
    final double drawnHeight = plotHeight * scale;
    final double originX = (size.width - drawnWidth) / 2;
    final double originY = (size.height - drawnHeight) / 2;

    Offset toCanvas(double x, double y) => Offset(
      originX + (x - bounds.minX) * scale,
      originY + (bounds.maxY - y) * scale,
    );

    _paintGrid(canvas, bounds, toCanvas, size);

    final Path path = Path();
    if (land.isPolygon) {
      final List<PlotPoint> points = land.points;
      path.moveTo(
        toCanvas(points.first.x, points.first.y).dx,
        toCanvas(points.first.x, points.first.y).dy,
      );
      for (final PlotPoint point in points.skip(1)) {
        final Offset offset = toCanvas(point.x, point.y);
        path.lineTo(offset.dx, offset.dy);
      }
      path.close();
    } else {
      path.addRect(
        Rect.fromPoints(
          toCanvas(bounds.minX, bounds.minY),
          toCanvas(bounds.maxX, bounds.maxY),
        ),
      );
    }

    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = strokeColor,
    );

    if (land.isPolygon) {
      final Paint vertexPaint = Paint()..color = vertexColor;
      for (final PlotPoint point in land.points) {
        canvas.drawCircle(toCanvas(point.x, point.y), 3.5, vertexPaint);
      }
    }
  }

  void _paintGrid(
    Canvas canvas,
    PlotBounds bounds,
    Offset Function(double x, double y) toCanvas,
    Size size,
  ) {
    final Paint paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (double x = 0; x <= bounds.width; x += 1) {
      canvas.drawLine(
        toCanvas(bounds.minX + x, bounds.minY),
        toCanvas(bounds.minX + x, bounds.maxY),
        paint,
      );
    }
    for (double y = 0; y <= bounds.height; y += 1) {
      canvas.drawLine(
        toCanvas(bounds.minX, bounds.minY + y),
        toCanvas(bounds.maxX, bounds.minY + y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PlotShapePainter oldDelegate) {
    return oldDelegate.land != land ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor;
  }
}
