import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../domain/building_rules.dart';
import '../controllers/floor_plan_controller.dart';
import 'floor_plan_painter.dart';
import 'plan_view.dart';

/// Interactive 2D plan canvas: drag to draw a room, tap to select, and use the
/// toolbar for doors and windows.
///
/// All geometry lives in the [FloorPlanController]; this widget only translates
/// pointer positions into plot metres and paints the result.
class FloorPlanCanvas extends StatefulWidget {
  const FloorPlanCanvas({
    super.key,
    required this.controller,
    this.showGrid = true,
  });

  final FloorPlanController controller;
  final bool showGrid;

  @override
  State<FloorPlanCanvas> createState() => _FloorPlanCanvasState();
}

class _FloorPlanCanvasState extends State<FloorPlanCanvas> {
  PlotPoint? _dragStart;
  PlotPoint? _dragEnd;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, Widget? _) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final Size size = Size(constraints.maxWidth, constraints.maxHeight);
            final PlanView view = PlanView(
              corners: widget.controller.land.corners,
              size: size,
            );

            return MouseRegion(
              cursor: widget.controller.tool == PlanTool.room
                  ? SystemMouseCursors.precise
                  : SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (TapUpDetails details) =>
                    _handleTap(view, details.localPosition),
                onPanStart: (DragStartDetails details) =>
                    _handlePanStart(view, details.localPosition),
                onPanUpdate: (DragUpdateDetails details) =>
                    _handlePanUpdate(view, details.localPosition),
                onPanEnd: (_) => _handlePanEnd(),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    size: size,
                    painter: FloorPlanPainter(
                      corners: widget.controller.land.corners,
                      plan: widget.controller.plan,
                      view: view,
                      selectedRoomId: widget.controller.selectedRoomId,
                      errorRoomIds: <String>{
                        for (final RuleViolation violation
                            in widget.controller.violations)
                          if (violation.isError && violation.roomId != null)
                            violation.roomId!,
                      },
                      draftRect: _draftRect(view),
                      surface: theme.colorScheme.surface,
                      outline: theme.colorScheme.outline,
                      primary: theme.colorScheme.primary,
                      danger: theme.colorScheme.error,
                      labelColor: theme.colorScheme.onSurface,
                      showGrid: widget.showGrid,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Rect? _draftRect(PlanView view) {
    final PlotPoint? start = _dragStart;
    final PlotPoint? end = _dragEnd;
    if (start == null || end == null) return null;

    final double left = start.x < end.x ? start.x : end.x;
    final double top = start.y < end.y ? start.y : end.y;
    final double width = (start.x - end.x).abs();
    final double height = (start.y - end.y).abs();
    if (width < 0.2 || height < 0.2) return null;

    return view.rectToPx(left, top, width, height);
  }

  void _handleTap(PlanView view, Offset localPosition) {
    final PlotPoint plot = view.toPlot(localPosition);
    widget.controller.selectRoomAt(plot.x, plot.y);
  }

  void _handlePanStart(PlanView view, Offset localPosition) {
    if (widget.controller.tool != PlanTool.room) {
      final PlotPoint plot = view.toPlot(localPosition);
      widget.controller.selectRoomAt(plot.x, plot.y);
      return;
    }

    setState(() {
      _dragStart = view.toPlot(localPosition);
      _dragEnd = _dragStart;
    });
  }

  void _handlePanUpdate(PlanView view, Offset localPosition) {
    if (_dragStart == null) return;
    setState(() => _dragEnd = view.toPlot(localPosition));
  }

  void _handlePanEnd() {
    final PlotPoint? start = _dragStart;
    final PlotPoint? end = _dragEnd;

    setState(() {
      _dragStart = null;
      _dragEnd = null;
    });

    if (start == null || end == null) return;
    widget.controller.addRoomFromDrag(start, end);
  }
}
