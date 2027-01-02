import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/land_plot.dart';
import '../../domain/survey_outline.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/widgets/app_text.dart';

/// Identifies the drawing surface, so tests and overlays can target it.
const Key editorCanvasKey = ValueKey<String>('plot-editor-canvas');

/// Freehand polygon editor for irregular plots.
///
/// Gestures:
/// * drag on empty space to trace the boundary (points are added as you move);
/// * drag an existing corner to move it;
/// * tap to drop a single corner;
/// * tap a side to type its exact length — the far corner slides along that
///   side, the shape, area and closure are recomputed, and a length that would
///   fold or break the outline is refused.
///
/// Coordinates snap to a 1 m grid, and the area is recomputed with the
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
  static const double _edgeTouchPx = 14;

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
    final PlotPoint point = geometry.toMetres(localPosition);
    if (_points.length >= 3) {
      final int? side = _nearestSide(point, geometry);
      if (side != null) {
        _editSideLength(side);
        return;
      }
    }
    setState(() => _points.add(point));
    _emit();
  }

  /// Side of the polygon a tap landed on, or `null` when the tap is closer to
  /// a corner (that one is dragged) or away from every edge.
  int? _nearestSide(PlotPoint point, _CanvasGeometry geometry) {
    if (_points.isEmpty) return null;
    int? nearest;
    double nearestDistance = _edgeTouchPx / geometry.scale;

    for (int i = 0; i < _points.length; i++) {
      final PlotPoint a = _points[i];
      final PlotPoint b = _points[(i + 1) % _points.length];
      if (point.isWithin(a, _vertexTouchPx / geometry.scale) ||
          point.isWithin(b, _vertexTouchPx / geometry.scale)) {
        continue;
      }
      final double distance = distanceToSegment(point, a, b);
      if (distance <= nearestDistance) {
        nearest = i;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  /// Asks for a new length for side [index] and applies it when the result is
  /// still a closed, non-crossing boundary.
  Future<void> _editSideLength(int index) async {
    final int n = _points.length;
    final PlotPoint a = _points[index];
    final PlotPoint b = _points[(index + 1) % n];
    final double current = a.distanceTo(b);
    if (current <= 0) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final double? entered = await showDialog<double>(
      context: context,
      builder: (BuildContext context) =>
          _SideLengthDialog(sideNumber: index + 1, currentLength: current),
    );
    if (entered == null || !mounted) return;
    if ((entered - current).abs() < 0.005) return;

    final List<PlotPoint> candidate = List<PlotPoint>.of(_points);
    final double ux = (b.x - a.x) / current;
    final double uy = (b.y - a.y) / current;
    final int movedIndex = index + 1 == n ? index : index + 1;
    final PlotPoint anchor = movedIndex == index ? b : a;
    final double sign = movedIndex == index ? -1 : 1;
    final PlotPoint moved = PlotPoint(
      x: anchor.x + sign * ux * entered,
      y: anchor.y + sign * uy * entered,
    );

    const double extent = AppConfig.maxPlotExtentMeters;
    if (moved.x < 0 || moved.y < 0 || moved.x > extent || moved.y > extent) {
      messenger.showSnackBar(
        SnackBar(
          content: AppText(
            'That length pushes the corner outside the drawing area.',
          ),
        ),
      );
      return;
    }

    candidate[movedIndex] = PlotPoint(
      x: snapToGrid(moved.x, step: 0.01),
      y: snapToGrid(moved.y, step: 0.01),
    );

    final SurveyResult check = SurveyOutline.fromCoordinates(<PlotPoint>[
      ...candidate,
      candidate.first,
    ]);
    if (!check.isValid) {
      messenger.showSnackBar(
        SnackBar(
          content: AppText(
            check.error ??
                'That length breaks the boundary. Check the outline.',
          ),
        ),
      );
      return;
    }

    setState(() => _points[movedIndex] = candidate[movedIndex]);
    _emit();
    messenger.showSnackBar(
      SnackBar(
        content: AppText(
          'Side ${index + 1} is now ${entered.toStringAsFixed(2)} m · '
          '${check.areaSqm.toStringAsFixed(2)} m² · closed',
        ),
      ),
    );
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
    final List<String> sideLabels = <String>[
      for (int i = 0; i < land.points.length; i++)
        context.tr(
          '${land.points[i].distanceTo(land.points[(i + 1) % land.points.length]).toStringAsFixed(2)} m',
        ),
    ];
    final SurveyResult validation = land.points.length >= 3
        ? SurveyOutline.fromCoordinates(<PlotPoint>[
            ...land.points,
            land.points.first,
          ])
        : SurveyResult.empty;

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
                // The long form only fits on a wide canvas; phones keep the
                // short hint and the dialog explains the rest.
                MediaQuery.sizeOf(context).width >= 560
                    ? 'Drag to trace · tap a corner · tap a side to type its '
                          'exact length'
                    : 'Drag to trace · tap a corner',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
                                sideLabels: sideLabels,
                                labelStyle: theme.textTheme.labelSmall!
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.80),
                                    ),
                                labelBackground: theme.colorScheme.surface,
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
        Wrap(
          spacing: 20,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _DraftMetric(
              label: 'Area',
              value: isComplete ? Formatters.area(land.areaSqm) : '—',
              highlight: isComplete,
            ),
            _DraftMetric(
              label: 'Perimeter',
              value: land.points.length >= 2
                  ? '${Formatters.grouped(land.perimeterMeters, decimals: 0)} m'
                  : '—',
            ),
            _DraftMetric(label: 'Corners', value: '${land.points.length}'),
            _DraftMetric(
              label: 'Closing gap',
              value: land.points.length >= 3
                  ? '${validation.gapMeters.toStringAsFixed(2)} m'
                  : '—',
              highlight: land.points.length >= 3,
            ),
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
    required this.sideLabels,
    required this.labelStyle,
    required this.labelBackground,
    required this.gridColor,
    required this.fillColor,
    required this.strokeColor,
  });

  final LandPlot land;
  final _CanvasGeometry geometry;

  /// Already translated length of every side, in polygon order.
  final List<String> sideLabels;
  final TextStyle labelStyle;
  final Color labelBackground;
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

    _paintSideLabels(canvas, points);
  }

  /// Writes the length of every side at its midpoint, on a small plate so the
  /// number stays readable over the grid, the fill and the 3D-free canvas.
  void _paintSideLabels(Canvas canvas, List<PlotPoint> points) {
    if (points.length < 2 || sideLabels.length != points.length) return;

    for (int i = 0; i < points.length; i++) {
      final Offset a = geometry.toCanvas(points[i]);
      final Offset b = geometry.toCanvas(points[(i + 1) % points.length]);
      if ((b - a).distance < 26) continue;
      final Offset midpoint = (a + b) / 2;

      final TextPainter text = TextPainter(
        text: TextSpan(text: sideLabels[i], style: labelStyle),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout();

      final Rect plate = Rect.fromCenter(
        center: midpoint,
        width: text.width + 8,
        height: text.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(plate, const Radius.circular(4)),
        Paint()..color = labelBackground.withValues(alpha: 0.92),
      );
      text.paint(canvas, midpoint - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(_PolygonDraftPainter oldDelegate) =>
      oldDelegate.land != land ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.geometry != geometry ||
      !_sameLabels(oldDelegate.sideLabels, sideLabels) ||
      oldDelegate.labelStyle != labelStyle;

  static bool _sameLabels(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Asks for the exact length of one side of the boundary.
class _SideLengthDialog extends StatefulWidget {
  const _SideLengthDialog({
    required this.sideNumber,
    required this.currentLength,
  });

  final int sideNumber;
  final double currentLength;

  @override
  State<_SideLengthDialog> createState() => _SideLengthDialogState();
}

class _SideLengthDialogState extends State<_SideLengthDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.currentLength.toStringAsFixed(2),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final double? value = double.tryParse(
      _controller.text.trim().replaceAll(',', '.'),
    );
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter a length greater than zero.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AlertDialog(
      title: AppText('Side ${widget.sideNumber} · exact length'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppText(
            'Type the surveyed length. The far corner slides along this side, '
            'the shape and the area are recalculated, and the outline has to '
            'stay closed.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.tr('Length'),
              suffixText: context.tr('m'),
              errorText: _error == null ? null : context.tr(_error!),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const AppText('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const AppText('Apply')),
      ],
    );
  }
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
