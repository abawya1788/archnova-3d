import 'package:material_ui/material_ui.dart';

/// Draws the faint blueprint grid used behind splash and auth screens.
class BlueprintGridPainter extends CustomPainter {
  const BlueprintGridPainter({
    required this.lineColor,
    this.step = 32,
    this.strokeWidth = 1,
  });

  final Color lineColor;
  final double step;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint minorPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.12)
      ..strokeWidth = strokeWidth;

    final Paint majorPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.28)
      ..strokeWidth = strokeWidth;

    int index = 0;

    for (double x = 0; x <= size.width; x += step, index++) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        index % 5 == 0 ? majorPaint : minorPaint,
      );
    }

    index = 0;
    for (double y = 0; y <= size.height; y += step, index++) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        index % 5 == 0 ? majorPaint : minorPaint,
      );
    }
  }

  @override
  bool shouldRepaint(BlueprintGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.step != step ||
      oldDelegate.strokeWidth != strokeWidth;
}
