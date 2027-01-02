import 'package:flutter/gestures.dart' show PointerHoverEvent;
import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../domain/building_rules.dart';
import '../../domain/entities/room.dart';
import '../../domain/entities/site_zone.dart';
import '../controllers/floor_plan_controller.dart';
import 'floor_plan_painter.dart';
import 'plan_view.dart';

/// What the pointer is currently doing on the plan.
enum _DragMode { none, draw, drawZone, move, moveZone, resize }

/// Interactive 2D plan canvas: drag empty land to draw a room, drag a room to
/// move it, drag a corner handle to resize it, tap to select.
///
/// All geometry lives in the [FloorPlanController]; this widget only translates
/// pointer positions into plot metres and paints the result.
class FloorPlanCanvas extends StatefulWidget {
  const FloorPlanCanvas({
    super.key,
    required this.controller,
    this.showGrid = true,
    this.enabled = true,
  });

  final FloorPlanController controller;
  final bool showGrid;

  /// When false the canvas only selects what is already drawn (viewer role).
  final bool enabled;

  @override
  State<FloorPlanCanvas> createState() => _FloorPlanCanvasState();
}

class _FloorPlanCanvasState extends State<FloorPlanCanvas> {
  _DragMode _mode = _DragMode.none;
  PlotPoint? _dragStart;
  PlotPoint? _dragEnd;
  Room? _dragRoom;
  SiteZone? _dragZone;
  RoomHandle? _handle;
  bool _hoveringHandle = false;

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
              cursor: _cursor(),
              onHover: (PointerHoverEvent event) =>
                  _handleHover(view, event.localPosition),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (TapUpDetails details) =>
                    _handleTap(view, details.localPosition),
                onPanStart: widget.enabled
                    ? (DragStartDetails details) =>
                          _handlePanStart(view, details.localPosition)
                    : null,
                onPanUpdate: (DragUpdateDetails details) =>
                    _handlePanUpdate(view, details.localPosition),
                onPanEnd: (_) => _handlePanEnd(),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    size: size,
                    painter: FloorPlanPainter(
                      translate: context.tr,
                      corners: widget.controller.land.corners,
                      plan: widget.controller.plan,
                      view: view,
                      selectedRoomId: widget.controller.selectedRoomId,
                      selectedZoneId: widget.controller.selectedZoneId,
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

  MouseCursor _cursor() {
    if (_mode == _DragMode.move || _mode == _DragMode.moveZone) {
      return SystemMouseCursors.grabbing;
    }
    if (_mode == _DragMode.resize || _hoveringHandle) {
      return SystemMouseCursors.resizeUpLeftDownRight;
    }
    return widget.controller.tool == PlanTool.room ||
            widget.controller.tool == PlanTool.zone
        ? SystemMouseCursors.precise
        : SystemMouseCursors.click;
  }

  void _handleHover(PlanView view, Offset localPosition) {
    if (_mode != _DragMode.none) return;
    final PlotPoint plot = view.toPlot(localPosition);
    final bool overHandle = widget.controller.handleAt(plot.x, plot.y) != null;
    if (overHandle != _hoveringHandle) {
      setState(() => _hoveringHandle = overHandle);
    }
  }

  Rect? _draftRect(PlanView view) {
    final PlotPoint? start = _dragStart;
    final PlotPoint? end = _dragEnd;
    if (start == null ||
        end == null ||
        (_mode != _DragMode.draw && _mode != _DragMode.drawZone)) {
      return null;
    }

    final double left = start.x < end.x ? start.x : end.x;
    final double top = start.y < end.y ? start.y : end.y;
    final double width = (start.x - end.x).abs();
    final double height = (start.y - end.y).abs();
    if (width < 0.2 || height < 0.2) return null;

    return view.rectToPx(left, top, width, height);
  }

  void _handleTap(PlanView view, Offset localPosition) {
    final PlotPoint plot = view.toPlot(localPosition);
    if (widget.controller.tool == PlanTool.zone) {
      widget.controller.selectZoneAt(plot.x, plot.y);
      return;
    }
    widget.controller.selectRoomAt(plot.x, plot.y);
  }

  void _handlePanStart(PlanView view, Offset localPosition) {
    final PlotPoint plot = view.toPlot(localPosition);

    if (widget.controller.tool == PlanTool.zone) {
      final SiteZone? zone = widget.controller.selectZoneAt(plot.x, plot.y);
      if (zone != null) {
        setState(() {
          _mode = _DragMode.moveZone;
          _dragZone = zone;
          _dragStart = plot;
        });
      } else {
        setState(() {
          _mode = _DragMode.drawZone;
          _dragStart = plot;
          _dragEnd = plot;
        });
      }
      return;
    }

    if (widget.controller.tool != PlanTool.room) {
      widget.controller.selectRoomAt(plot.x, plot.y);
      return;
    }

    final RoomHandle? handle = widget.controller.handleAt(plot.x, plot.y);
    if (handle != null) {
      setState(() {
        _mode = _DragMode.resize;
        _handle = handle;
        _dragRoom = widget.controller.selectedRoom;
        _dragStart = plot;
      });
      return;
    }

    final Room? room = widget.controller.selectRoomAt(plot.x, plot.y);
    if (room != null) {
      setState(() {
        _mode = _DragMode.move;
        _dragRoom = room;
        _dragStart = plot;
      });
      return;
    }

    setState(() {
      _mode = _DragMode.draw;
      _dragStart = plot;
      _dragEnd = plot;
    });
  }

  void _handlePanUpdate(PlanView view, Offset localPosition) {
    final PlotPoint plot = view.toPlot(localPosition);
    final PlotPoint? origin = _dragStart;
    final Room? room = _dragRoom;

    switch (_mode) {
      case _DragMode.draw:
      case _DragMode.drawZone:
        setState(() => _dragEnd = plot);
      case _DragMode.move:
        if (room == null || origin == null) return;
        widget.controller.moveRoom(
          room.id,
          room.x + (plot.x - origin.x),
          room.y + (plot.y - origin.y),
        );
      case _DragMode.resize:
        if (room == null || _handle == null) return;
        widget.controller.resizeRoom(room.id, _handle!, plot.x, plot.y);
      case _DragMode.moveZone:
        final SiteZone? zone = _dragZone;
        if (zone == null || origin == null) return;
        widget.controller.moveZone(
          zone.id,
          zone.x + (plot.x - origin.x),
          zone.y + (plot.y - origin.y),
        );
      case _DragMode.none:
        break;
    }
  }

  void _handlePanEnd() {
    final PlotPoint? start = _dragStart;
    final PlotPoint? end = _dragEnd;
    final _DragMode finished = _mode;

    setState(() {
      _mode = _DragMode.none;
      _dragStart = null;
      _dragEnd = null;
      _dragRoom = null;
      _dragZone = null;
      _handle = null;
    });

    if (start == null || end == null) return;
    switch (finished) {
      case _DragMode.draw:
        widget.controller.addRoomFromDrag(start, end);
      case _DragMode.drawZone:
        widget.controller.addZoneFromDrag(start, end);
      case _DragMode.move:
      case _DragMode.moveZone:
      case _DragMode.resize:
      case _DragMode.none:
        break;
    }
  }
}
