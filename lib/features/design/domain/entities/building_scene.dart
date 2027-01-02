import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show Color, immutable;

import 'floor_plan.dart';
import 'room.dart';
import 'site_zone.dart';

/// A point in scene space: x runs east, y runs south, z runs up, all in metres.
@immutable
class Point3 {
  const Point3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Point3 operator -(Point3 other) =>
      Point3(x - other.x, y - other.y, z - other.z);

  Point3 cross(Point3 other) => Point3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  double get length => math.sqrt(x * x + y * y + z * z);

  Point3 get normalized {
    final double len = length;
    if (len == 0) return const Point3(0, 0, 1);
    return Point3(x / len, y / len, z / len);
  }
}

/// What a face represents, which decides its colour and how it is shaded.
enum FaceKind { ground, site, floor, wall, glass }

/// A flat polygon in scene space, painted back to front.
@immutable
class SceneFace {
  const SceneFace({
    required this.points,
    required this.kind,
    required this.color,
  });

  final List<Point3> points;
  final FaceKind kind;
  final Color color;

  Point3 get normal {
    if (points.length < 3) return const Point3(0, 0, 1);
    return (points[1] - points[0]).cross(points[2] - points[0]).normalized;
  }

  Point3 get centroid {
    double x = 0;
    double y = 0;
    double z = 0;
    for (final Point3 point in points) {
      x += point.x;
      y += point.y;
      z += point.z;
    }
    final double n = points.length.toDouble();
    return Point3(x / n, y / n, z / n);
  }
}

/// Wall height used when extruding a plan into 3D.
class BuildingSceneDefaults {
  const BuildingSceneDefaults._();

  static const double wallHeightM = 2.7;
  static const double doorHeightM = 2.1;
  static const double windowHeightM = 1.2;
  static const double wallThicknessM = 0.2;
}

/// Turns a 2D [FloorPlan] into the boxes the 3D view paints.
///
/// Walls are extruded around every room edge and cut around doors and windows,
/// which is why an opening shows up as two or three separate pieces: the wall
/// either side of it, plus a lintel above (and a sill below, for windows).
/// Boxes that coincide (two rooms sharing a wall) are emitted once.
@immutable
class BuildingScene {
  const BuildingScene({
    required this.faces,
    required this.radius,
    required this.height,
  });

  factory BuildingScene.fromPlan(
    FloorPlan plan, {
    double wallHeight = BuildingSceneDefaults.wallHeightM,
    Color Function(RoomKind kind)? colorOf,
  }) {
    final List<SceneFace> faces = <SceneFace>[];
    final Set<String> seen = <String>{};
    double maxZ = wallHeight;

    for (final Room room in plan.rooms) {
      // Floor slab, lifted a hair above the ground to avoid z-fighting.
      faces.add(
        SceneFace(
          points: <Point3>[
            Point3(room.x, room.y, 0.02),
            Point3(room.right, room.y, 0.02),
            Point3(room.right, room.bottom, 0.02),
            Point3(room.x, room.bottom, 0.02),
          ],
          kind: FaceKind.floor,
          // Floors keep a hint of the room colour but stay light so the walls
          // and openings remain the readable part of the preview.
          color: Color.lerp(
            colorOf?.call(room.kind) ?? const Color(0xFF9AA7B8),
            const Color(0xFFF7F4EE),
            0.72,
          )!,
        ),
      );

      for (final WallSide side in WallSide.values) {
        _addWall(
          faces: faces,
          seen: seen,
          room: room,
          side: side,
          wallHeight: wallHeight,
        );
      }
    }

    // Outdoor areas are flat patches, painted under the walls.
    for (final SiteZone zone in plan.zones) {
      faces.add(
        SceneFace(
          points: <Point3>[
            Point3(zone.x, zone.y, 0.01),
            Point3(zone.right, zone.y, 0.01),
            Point3(zone.right, zone.bottom, 0.01),
            Point3(zone.x, zone.bottom, 0.01),
          ],
          kind: FaceKind.site,
          color: zone.kind.color,
        ),
      );
    }

    final (double minX, double minY, double maxX, double maxY) = plan.bounds;
    final double radius = plan.isEmpty
        ? 6
        : math.max(maxX - minX, maxY - minY) / 2;

    return BuildingScene(
      faces: faces,
      radius: radius <= 0 ? 6 : radius,
      height: maxZ,
    );
  }

  final List<SceneFace> faces;

  /// Half the footprint diagonal, used to frame the camera.
  final double radius;
  final double height;

  /// Ground plane covering the whole land boundary.
  static SceneFace groundFor(List<Point3> corners) => SceneFace(
    points: <Point3>[
      for (final Point3 corner in corners) Point3(corner.x, corner.y, 0),
    ],
    kind: FaceKind.ground,
    color: const Color(0xFF9CB380),
  );

  static void _addWall({
    required List<SceneFace> faces,
    required Set<String> seen,
    required Room room,
    required WallSide side,
    required double wallHeight,
  }) {
    final double length = room.wallLength(side);
    final List<RoomOpening> openings = room.openingsOn(side)
      ..sort((RoomOpening a, RoomOpening b) => a.offset.compareTo(b.offset));

    double cursor = 0;
    for (final RoomOpening opening in openings) {
      final double start = opening.offset.clamp(0.0, length);
      final double end = opening.endOffset.clamp(0.0, length);
      if (start > cursor) {
        _addWallBox(faces, seen, room, side, cursor, start, 0, wallHeight);
      }

      final double bottom = opening.kind == OpeningKind.window
          ? opening.sillHeight
          : 0;
      final double top = opening.kind == OpeningKind.window
          ? opening.sillHeight + BuildingSceneDefaults.windowHeightM
          : BuildingSceneDefaults.doorHeightM;

      if (bottom > 0) {
        _addWallBox(faces, seen, room, side, start, end, 0, bottom);
      }
      if (top < wallHeight) {
        _addWallBox(faces, seen, room, side, start, end, top, wallHeight);
      }
      // The glass pane itself, so windows read as glazing from outside.
      if (opening.kind == OpeningKind.window) {
        faces.add(_pane(room, side, start, end, bottom, top));
      }
      cursor = math.max(cursor, end);
    }

    if (cursor < length) {
      _addWallBox(faces, seen, room, side, cursor, length, 0, wallHeight);
    }
  }

  static void _addWallBox(
    List<SceneFace> faces,
    Set<String> seen,
    Room room,
    WallSide side,
    double from,
    double to,
    double bottom,
    double top,
  ) {
    if (to - from < 0.01 || top - bottom < 0.01) return;

    const double half = BuildingSceneDefaults.wallThicknessM / 2;
    late final double x0, y0, x1, y1;
    switch (side) {
      case WallSide.north:
        x0 = room.x + from;
        x1 = room.x + to;
        y0 = room.y - half;
        y1 = room.y + half;
      case WallSide.south:
        x0 = room.x + from;
        x1 = room.x + to;
        y0 = room.bottom - half;
        y1 = room.bottom + half;
      case WallSide.west:
        y0 = room.y + from;
        y1 = room.y + to;
        x0 = room.x - half;
        x1 = room.x + half;
      case WallSide.east:
        y0 = room.y + from;
        y1 = room.y + to;
        x0 = room.right - half;
        x1 = room.right + half;
    }

    final String key = <double>[
      x0,
      y0,
      x1,
      y1,
      bottom,
      top,
    ].map((double value) => value.toStringAsFixed(3)).join(':');
    if (!seen.add(key)) return;

    final Color wall = const Color(0xFFF2EFE9);
    final Point3 a = Point3(x0, y0, bottom);
    final Point3 b = Point3(x1, y0, bottom);
    final Point3 c = Point3(x1, y1, bottom);
    final Point3 d = Point3(x0, y1, bottom);
    final Point3 aTop = Point3(x0, y0, top);
    final Point3 bTop = Point3(x1, y0, top);
    final Point3 cTop = Point3(x1, y1, top);
    final Point3 dTop = Point3(x0, y1, top);

    faces
      ..add(
        SceneFace(
          points: <Point3>[aTop, bTop, cTop, dTop],
          kind: FaceKind.wall,
          color: wall,
        ),
      )
      ..add(
        SceneFace(
          points: <Point3>[a, d, dTop, aTop],
          kind: FaceKind.wall,
          color: wall,
        ),
      )
      ..add(
        SceneFace(
          points: <Point3>[b, bTop, cTop, c],
          kind: FaceKind.wall,
          color: wall,
        ),
      )
      ..add(
        SceneFace(
          points: <Point3>[a, aTop, bTop, b],
          kind: FaceKind.wall,
          color: wall,
        ),
      )
      ..add(
        SceneFace(
          points: <Point3>[c, cTop, dTop, d],
          kind: FaceKind.wall,
          color: wall,
        ),
      );
  }

  static SceneFace _pane(
    Room room,
    WallSide side,
    double from,
    double to,
    double bottom,
    double top,
  ) {
    late final Point3 p0, p1;
    switch (side) {
      case WallSide.north:
        p0 = Point3(room.x + from, room.y, bottom);
        p1 = Point3(room.x + to, room.y, bottom);
      case WallSide.south:
        p0 = Point3(room.x + from, room.bottom, bottom);
        p1 = Point3(room.x + to, room.bottom, bottom);
      case WallSide.west:
        p0 = Point3(room.x, room.y + from, bottom);
        p1 = Point3(room.x, room.y + to, bottom);
      case WallSide.east:
        p0 = Point3(room.right, room.y + from, bottom);
        p1 = Point3(room.right, room.y + to, bottom);
    }

    return SceneFace(
      points: <Point3>[
        p0,
        p1,
        Point3(p1.x, p1.y, top),
        Point3(p0.x, p0.y, top),
      ],
      kind: FaceKind.glass,
      color: const Color(0xFF9EC5E8),
    );
  }
}
