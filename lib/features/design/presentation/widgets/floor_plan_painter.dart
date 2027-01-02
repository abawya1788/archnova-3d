import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;

import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../domain/entities/floor_plan.dart';
import '../../domain/entities/room.dart';
import '../../domain/entities/site_zone.dart';
import 'plan_grid.dart';
import 'plan_view.dart';

/// Stable colour per room use, shared by the canvas and the toolbar chips.
Color roomKindColor(RoomKind kind) => switch (kind) {
  RoomKind.living => const Color(0xFF3C7BFF),
  RoomKind.bedroom => const Color(0xFF7A5CFF),
  RoomKind.kitchen => const Color(0xFFF5A524),
  RoomKind.bathroom => const Color(0xFF16C7A8),
  RoomKind.office => const Color(0xFF4E8CFF),
  RoomKind.garage => const Color(0xFF8896AB),
  RoomKind.corridor => const Color(0xFF8A93A3),
};

/// Draws the land boundary, the rooms on top if it, their walls, doors and
/// windows, the current drag and the selection/validation highlights.
class FloorPlanPainter extends CustomPainter {
  FloorPlanPainter({
    required this.corners,
    required this.plan,
    required this.view,
    required this.selectedRoomId,
    required this.selectedZoneId,
    required this.errorRoomIds,
    required this.draftRect,
    required this.surface,
    required this.outline,
    required this.primary,
    required this.danger,
    required this.labelColor,
    this.showGrid = true,
    this.translate = _identity,
  });

  /// Canvas labels are painted, not built, so the page passes
  /// `context.tr` in to keep them in the active language.
  final String Function(String input) translate;

  static String _identity(String input) => input;

  final List<PlotPoint> corners;
  final FloorPlan plan;
  final PlanView view;
  final String? selectedRoomId;
  final String? selectedZoneId;
  final Set<String> errorRoomIds;
  final Rect? draftRect;
  final Color surface;
  final Color outline;
  final Color primary;
  final Color danger;
  final Color labelColor;
  final bool showGrid;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas, size);
    _paintLand(canvas);
    _paintZones(canvas);
    _paintRooms(canvas);
    _paintDraft(canvas);
    _paintLandLabel(canvas);
  }

  /// Outdoor areas sit under the building so rooms stay the focus.
  void _paintZones(Canvas canvas) {
    for (final SiteZone zone in plan.zones) {
      final Rect rect = view.rectToPx(zone.x, zone.y, zone.width, zone.height);
      final bool selected = zone.id == selectedZoneId;
      final bool hasError = errorRoomIds.contains(zone.id);

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = zone.kind.color.withValues(alpha: 0.16),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.2 : 1.2
          ..color = hasError
              ? danger
              : zone.kind.color.withValues(alpha: selected ? 1 : 0.75),
      );

      final TextPainter label = TextPainter(
        text: TextSpan(
          text: zone.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: zone.kind.color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - 8);
      if (rect.width > label.width + 10 && rect.height > 18) {
        label.paint(canvas, rect.topLeft + const Offset(5, 4));
      }
    }
  }

  /// Two batched paths (minor and major) instead of one draw call per line:
  /// the grid is the one part of the plan that scales with plot size.
  void _paintGrid(Canvas canvas, Size size) {
    if (!showGrid) return;
    final PlotBounds bounds = PlotBounds.of(corners);
    if (bounds.maxX <= bounds.minX || bounds.maxY <= bounds.minY) return;

    final PlanGrid grid = PlanGrid.forView(
      bounds: bounds,
      pxPerMetre: view.scale,
    );

    final double top = view.originY + bounds.minY * view.scale;
    final double bottom = view.originY + bounds.maxY * view.scale;
    final double left = view.originX + bounds.minX * view.scale;
    final double right = view.originX + bounds.maxX * view.scale;

    final Path minor = Path();
    for (final double x in grid.minorX) {
      final double px = view.originX + x * view.scale;
      minor
        ..moveTo(px, top)
        ..lineTo(px, bottom);
    }
    for (final double y in grid.minorY) {
      final double py = view.originY + y * view.scale;
      minor
        ..moveTo(left, py)
        ..lineTo(right, py);
    }

    final Path major = Path();
    for (final double x in grid.majorX) {
      final double px = view.originX + x * view.scale;
      major
        ..moveTo(px, top)
        ..lineTo(px, bottom);
    }
    for (final double y in grid.majorY) {
      final double py = view.originY + y * view.scale;
      major
        ..moveTo(left, py)
        ..lineTo(right, py);
    }

    canvas
      ..drawPath(
        minor,
        Paint()
          ..color = outline.withValues(alpha: 0.28)
          ..strokeWidth = 0.7,
      )
      ..drawPath(
        major,
        Paint()
          ..color = outline.withValues(alpha: 0.6)
          ..strokeWidth = 1,
      );
  }

  void _paintLand(Canvas canvas) {
    final Path path = view.landPath;
    canvas.drawPath(path, Paint()..color = primary.withValues(alpha: 0.06));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = primary.withValues(alpha: 0.85),
    );
  }

  void _paintRooms(Canvas canvas) {
    for (final Room room in plan.rooms) {
      final Rect rect = view.rectToPx(room.x, room.y, room.width, room.height);
      final bool selected = room.id == selectedRoomId;
      final bool hasError = errorRoomIds.contains(room.id);
      final Color tint = roomKindColor(room.kind);

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()..color = tint.withValues(alpha: selected ? 0.26 : 0.16),
      );

      final double wall = math.max(view.lengthToPx(room.wallThicknessM), 2.2);
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = wall
          ..color = hasError
              ? danger
              : tint.withValues(alpha: selected ? 0.95 : 0.7),
      );

      _paintOpenings(canvas, room, rect);

      if (selected) {
        final Paint handle = Paint()..color = primary;
        for (final Offset corner in <Offset>[
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ]) {
          canvas.drawCircle(corner, 3.4, handle);
        }
        canvas.drawRect(
          rect.inflate(wall / 2 + 3),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = primary.withValues(alpha: 0.55),
        );
      }

      _paintRoomLabel(canvas, room, rect, selected);
    }
  }

  void _paintOpenings(Canvas canvas, Room room, Rect rect) {
    for (final RoomOpening opening in room.openings) {
      final Rect gap = _openingRect(room, opening, rect);
      final Paint eraser = Paint()
        ..color = surface
        ..strokeWidth = math.max(view.lengthToPx(room.wallThicknessM), 2.2)
        ..strokeCap = StrokeCap.butt;

      if (opening.side.togglesWidth) {
        final double y = opening.side == WallSide.north
            ? rect.top
            : rect.bottom;
        canvas.drawLine(Offset(gap.left, y), Offset(gap.right, y), eraser);
        canvas.drawLine(
          Offset(gap.left, y),
          Offset(gap.right, y),
          Paint()
            ..color = roomKindColor(room.kind)
            ..strokeWidth = 1.2,
        );
      } else {
        final double x = opening.side == WallSide.west ? rect.left : rect.right;
        canvas.drawLine(Offset(x, gap.top), Offset(x, gap.bottom), eraser);
        canvas.drawLine(
          Offset(x, gap.top),
          Offset(x, gap.bottom),
          Paint()
            ..color = roomKindColor(room.kind)
            ..strokeWidth = 1.2,
        );
      }

      final Paint arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = roomKindColor(room.kind).withValues(alpha: 0.9);

      if (opening.kind == OpeningKind.door) {
        // Quarter-circle swing indicator, drawn inside the room.
        final double span = gap.longestSide * 0.9;
        final Offset hinge = switch (opening.side) {
          WallSide.north => Offset(gap.left, rect.top),
          WallSide.south => Offset(gap.left, rect.bottom),
          WallSide.west => Offset(rect.left, gap.top),
          WallSide.east => Offset(rect.right, gap.top),
        };
        final Rect arcRect = switch (opening.side) {
          WallSide.north => Rect.fromCircle(center: hinge, radius: span),
          WallSide.south => Rect.fromCircle(center: hinge, radius: span),
          WallSide.west => Rect.fromCircle(center: hinge, radius: span),
          WallSide.east => Rect.fromCircle(center: hinge, radius: span),
        };
        final double startAngle = switch (opening.side) {
          WallSide.north => 0,
          WallSide.east => math.pi / 2,
          WallSide.south => math.pi,
          WallSide.west => -math.pi / 2,
        };
        canvas.drawArc(arcRect, startAngle, math.pi / 2, false, arcPaint);
      } else {
        // Windows read as a thin double line across the wall.
        if (opening.side.togglesWidth) {
          final double y = opening.side == WallSide.north
              ? rect.top
              : rect.bottom;
          for (final double offset in <double>[-1.8, 1.8]) {
            canvas.drawLine(
              Offset(gap.left, y + offset),
              Offset(gap.right, y + offset),
              arcPaint,
            );
          }
        } else {
          final double x = opening.side == WallSide.west
              ? rect.left
              : rect.right;
          for (final double offset in <double>[-1.8, 1.8]) {
            canvas.drawLine(
              Offset(x + offset, gap.top),
              Offset(x + offset, gap.bottom),
              arcPaint,
            );
          }
        }
      }
    }
  }

  Rect _openingRect(Room room, RoomOpening opening, Rect rect) {
    final double start = view.lengthToPx(opening.offset);
    final double length = view.lengthToPx(opening.width);
    return switch (opening.side) {
      WallSide.north => Rect.fromLTWH(rect.left + start, rect.top, length, 0),
      WallSide.south => Rect.fromLTWH(
        rect.left + start,
        rect.bottom,
        length,
        0,
      ),
      WallSide.west => Rect.fromLTWH(rect.left, rect.top + start, 0, length),
      WallSide.east => Rect.fromLTWH(rect.right, rect.top + start, 0, length),
    };
  }

  void _paintRoomLabel(Canvas canvas, Room room, Rect rect, bool selected) {
    if (rect.width < 44 || rect.height < 30) return;

    final TextPainter painter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
      text: TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: room.name,
            style: TextStyle(
              color: labelColor,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
          TextSpan(
            text: translate('\n${room.area.toStringAsFixed(1)} m²'),
            style: TextStyle(
              color: labelColor.withValues(alpha: 0.7),
              fontSize: 10,
            ),
          ),
        ],
      ),
    )..layout(maxWidth: rect.width - 8);

    painter.paint(
      canvas,
      Rect.fromCenter(
        center: rect.center,
        width: rect.width - 8,
        height: painter.height,
      ).topLeft,
    );
  }

  void _paintDraft(Canvas canvas) {
    final Rect? draft = draftRect;
    if (draft == null) return;

    final Paint dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = primary.withValues(alpha: 0.9);

    canvas.drawRect(draft, dash);
    canvas.drawRect(draft, Paint()..color = primary.withValues(alpha: 0.12));

    final TextPainter label = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text:
            '${(draft.width / view.scale).toStringAsFixed(1)} × '
            '${(draft.height / view.scale).toStringAsFixed(1)} m',
        style: TextStyle(
          color: labelColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    )..layout();
    label.paint(canvas, draft.topLeft - Offset(0, label.height + 4));
  }

  void _paintLandLabel(Canvas canvas) {
    if (corners.isEmpty) return;

    final TextPainter label = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: translate(
          'Land ${polygonAreaSqm(corners).toStringAsFixed(1)} m²',
        ),
        style: TextStyle(
          color: labelColor.withValues(alpha: 0.65),
          fontSize: 10,
          letterSpacing: 0.4,
        ),
      ),
    )..layout();

    label.paint(canvas, const Offset(10, 8));
  }

  @override
  bool shouldRepaint(covariant FloorPlanPainter old) {
    // Comparing the error set by content, not by length: swapping which room is
    // broken must repaint too.
    return old.plan != plan ||
        old.selectedRoomId != selectedRoomId ||
        old.selectedZoneId != selectedZoneId ||
        old.draftRect != draftRect ||
        !setEquals(old.errorRoomIds, errorRoomIds) ||
        old.corners != corners ||
        old.showGrid != showGrid ||
        old.surface != surface ||
        old.outline != outline ||
        old.primary != primary ||
        old.danger != danger ||
        old.labelColor != labelColor ||
        old.view.size != view.size ||
        old.view.scale != view.scale;
  }
}
