import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/land_plot.dart';
import '../../../../shared/widgets/app_text.dart';

/// Identifies the drawing surface, so tests and overlays can target it.
const Key editorCanvasKey = ValueKey<String>('plot-editor-canvas');

/// Freehand polygon editor for irregular plots.
///
/// Gestures:
/// * drag on empty space to trace the boundary (points are added as you move);
/// * drag an existing corner to move it;
/// * tap to drop a single corner.
///
/// Coordinates snap to a 0.5 m grid, and the area is recomputed with the
/// shoelace formula on every change.
class PlotPolygonEditor extends StatefulWidget {
  const PlotPolygonEditor({
    super.key,
    required this.onChanged,
    this.initialPoints = const <PlotPoint>[],
  });

  final ValueChanged<LandPlot> onChanged;
  final List<PlotPoint> initialPoints;

  @override
  State<PlotPolygonEditor> createState() => _PlotPolygonEditorState();
}

class _PlotPolygonEditorState extends State<PlotPolygonEditor> {
  static const double _snapStep = 1;
  static const double _vertexTouchPx = 18;

  late final List<PlotPoint> _points = List<PlotPoint>.of(widget.initialPoints);
  int? _draggedVertex;
  bool _isDrawing = false;

  LandPlot get _land => LandPlot.polygon(_points);

  void _emit() => widget.onChanged(_land);

  void _undo() {
    if (_points.isEmpty) return;
    setState(_points.removeLast);
    _emit();
  }

  void _clear() {
    if (_points.isEmpty) return;
    setState(_points.clear);
    _emit();
  }

  void _handleTap(Offset localPosition, _CanvasGeometry geometry) {
    setState(() => _points.add(geometry.toMetres(localPosition)));
    _emit();
  }

  void _handlePanStart(DragStartDetails details, _CanvasGeometry geometry) {
    final PlotPoint point = geometry.toMetres(details.localPosition);
    final int? vertex = _nearestVertex(point, geometry);

    setState(() {
      if (vertex != null) {
        _draggedVertex = vertex;
      } else {
        _isDrawing = true;
        _points.add(point);
      }
    });
    _emit();
  }

  void _handlePanUpdate(DragUpdateDetails details, _CanvasGeometry geometry) {
    final PlotPoint point = geometry.toMetres(details.localPosition);

    if (_draggedVertex != null) {
      setState(() => _points[_draggedVertex!] = point);
    } else if (_isDrawing) {
      if (_points.isEmpty || _points.last.distanceTo(point) >= _snapStep) {
        setState(() => _points.add(point));
      }
    }
    _emit();
  }

  void _handlePanEnd() {
    _draggedVertex = null;
    _isDrawing = false;
    _emit();
  }

  int? _nearestVertex(PlotPoint point, _CanvasGeometry geometry) {
    int? nearest;
    double nearestDistance = _vertexTouchPx / geometry.scale;

    for (int i = 0; i < _points.length; i++) {
      final double distance = _points[i].distanceTo(point);
      if (distance <= nearestDistance) {
        nearest = i;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final LandPlot land = _land;
    final bool isComplete = land.points.length >= 3 && land.isValid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              Icons.gesture,
              size: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: AppText(
                'Drag to trace the boundary · tap to drop a corner',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _points.isEmpty ? null : _undo,
              icon: const Icon(Icons.undo, size: 16),
              label: const AppText('Undo'),
            ),
            TextButton.icon(
              onPressed: _points.isEmpty ? null : _clear,
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const AppText('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final _CanvasGeometry geometry = _CanvasGeometry.fit(
              constraints.maxWidth,
            );

            return Center(
              child: SizedBox(
                width: geometry.width,
                height: geometry.height,
                child: GestureDetector(
                  key: editorCanvasKey,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (TapUpDetails details) =>
                      _handleTap(details.localPosition, geometry),
                  onPanStart: (DragStartDetails details) =>
                      _handlePanStart(details, geometry),
                  onPanUpdate: (DragUpdateDetails details) =>
                      _handlePanUpdate(details, geometry),
                  onPanEnd: (_) => _handlePanEnd(),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHigh
                            .withValues(alpha: 0.45),
                      ),
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _PolygonDraftPainter(
                                land: land,
                                geometry: geometry,
                                gridColor: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.12),
                                fillColor: AppColors.primary.withValues(
                                  alpha: 0.18,
                                ),
                                strokeColor: AppColors.primary,
                              ),
                            ),
                          ),
                          if (_points.isEmpty)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.draw_outlined,
                                        size: 32,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.3),
                                      ),
                                      const SizedBox(height: 8),
                                      AppText(
                                        'Draw your land boundary here',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.45),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            _DraftMetric(
              label: 'Area',
              value: isComplete ? Formatters.area(land.areaSqm) : '—',
              highlight: isComplete,
            ),
            const SizedBox(width: 20),
            _DraftMetric(
              label: 'Perimeter',
              value: land.points.length >= 2
                  ? '${Formatters.grouped(land.perimeterMeters, decimals: 0)} m'
                  : '—',
            ),
            const SizedBox(width: 20),
            _DraftMetric(label: 'Corners', value: '${land.points.length}'),
            const Spacer(),
            if (isComplete)
              const Icon(Icons.check_circle, size: 18, color: AppColors.accent),
          ],
        ),
      ],
    );
  }
}

/// Maps canvas pixels to metres (and back) for the square drawing area.
class _CanvasGeometry {
  const _CanvasGeometry({
    required this.width,
    required this.height,
    required this.scale,
    required this.origin,
  });

  factory _CanvasGeometry.fit(double availableWidth) {
    const double extent = AppConfig.maxPlotExtentMeters;
    final double side = math.min(availableWidth, 380);
    final double scale = (side - 28) / extent;

    return _CanvasGeometry(
      width: side,
      height: side,
      scale: scale,
      origin: const Offset(14, 14),
    );
  }

  final double width;
  final double height;
  final double scale;
  final Offset origin;

  /// Grid spacing in metres that stays at least [minPixels] apart on screen.
  double gridStep(double minPixels) {
    double step = 1;
    while (step * scale < minPixels) {
      step *= 2;
    }
    return step;
  }

  PlotPoint toMetres(Offset local) {
    const double extent = AppConfig.maxPlotExtentMeters;
    final double metresPerPixel = 1 / scale;
    final double x = (local.dx - origin.dx) * metresPerPixel;
    final double y = extent - (local.dy - origin.dy) * metresPerPixel;

    return PlotPoint(
      x: snapToGrid(x.clamp(0, extent)),
      y: snapToGrid(y.clamp(0, extent)),
    );
  }

  Offset toCanvas(PlotPoint point) => Offset(
    origin.dx + point.x * scale,
    origin.dy + (AppConfig.maxPlotExtentMeters - point.y) * scale,
  );
}

class _PolygonDraftPainter extends CustomPainter {
  const _PolygonDraftPainter({
    required this.land,
    required this.geometry,
    required this.gridColor,
    required this.fillColor,
    required this.strokeColor,
  });

  final LandPlot land;
  final _CanvasGeometry geometry;
  final Color gridColor;
  final Color fillColor;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double extent = AppConfig.maxPlotExtentMeters;
    final double step = geometry.gridStep(8);
    final double majorStep = step * 5;

    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final Paint majorPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.75)
      ..strokeWidth = 1.3;

    for (double metre = 0; metre <= extent; metre += step) {
      final bool isMajor =
          (metre % majorStep).abs() < 0.001 ||
          (majorStep - metre % majorStep).abs() < 0.001;
      final Paint paint = isMajor ? majorPaint : gridPaint;
      canvas.drawLine(
        geometry.toCanvas(PlotPoint(x: metre, y: 0)),
        geometry.toCanvas(PlotPoint(x: metre, y: extent)),
        paint,
      );
      canvas.drawLine(
        geometry.toCanvas(PlotPoint(x: 0, y: metre)),
        geometry.toCanvas(PlotPoint(x: extent, y: metre)),
        paint,
      );
    }

    final List<PlotPoint> points = land.points;
    if (points.isEmpty) return;

    final Path path = Path()
      ..moveTo(
        geometry.toCanvas(points.first).dx,
        geometry.toCanvas(points.first).dy,
      );
    for (final PlotPoint point in points.skip(1)) {
      final Offset offset = geometry.toCanvas(point);
      path.lineTo(offset.dx, offset.dy);
    }

    if (points.length >= 3) {
      path.close();
      canvas.drawPath(path, Paint()..color = fillColor);
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = strokeColor,
    );

    final Paint vertexFill = Paint()..color = Colors.white;
    final Paint vertexStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = strokeColor;
    final double radius = points.length > 24 ? 2.6 : 4;

    for (final PlotPoint point in points) {
      final Offset offset = geometry.toCanvas(point);
      canvas.drawCircle(offset, radius, vertexFill);
      canvas.drawCircle(offset, radius, vertexStroke);
    }
  }

  @override
  bool shouldRepaint(_PolygonDraftPainter oldDelegate) =>
      oldDelegate.land != land ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.geometry != geometry;
}

class _DraftMetric extends StatelessWidget {
  const _DraftMetric({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 2),
        AppText(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlight ? AppColors.primary : null,
          ),
        ),
      ],
    );
  }
}
