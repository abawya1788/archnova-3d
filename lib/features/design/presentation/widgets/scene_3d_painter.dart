import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/entities/building_scene.dart';

/// Paints an extruded [BuildingScene] with a hand-rolled camera.
///
/// There is no 3D engine behind this: faces are projected with a fixed
/// perspective camera, shaded by their normal against one light direction and
/// painted back to front. That is enough for a dollhouse preview and keeps the
/// app free of a heavyweight dependency.
class Scene3DPainter extends CustomPainter {
  const Scene3DPainter({
    required this.scene,
    required this.groundCorners,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.background,
    required this.outline,
  });

  final BuildingScene scene;
  final List<Point3> groundCorners;
  final double yaw;
  final double pitch;
  final double zoom;
  final Color background;
  final Color outline;

  static const Point3 _light = Point3(-0.45, -0.55, 0.72);

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            background,
            Color.lerp(background, const Color(0xFF9CB380), 0.25)!,
          ],
        ).createShader(rect),
    );

    if (groundCorners.isEmpty) return;

    final (double cx, double cy) = _center();
    final (double minX, double minY, double maxX, double maxY) = _groundBounds();
    // Frame the land, not just the building: the ground is always on screen and
    // the camera distance follows its half-diagonal so corners stay visible.
    final double extent = math.sqrt(
          math.pow(maxX - minX, 2) + math.pow(maxY - minY, 2),
        ) /
        2;
    final double dist = (extent <= 0 ? scene.radius : extent) * 2.6 / zoom;
    final double focal = size.shortestSide * 2.1;
    final Offset origin = Offset(size.width / 2, size.height * 0.56);

    Offset project(Point3 point) {
      final double dx = point.x - cx;
      final double dy = point.y - cy;
      final double dz = point.z - scene.height * 0.35;
      final double rx = dx * math.cos(yaw) - dy * math.sin(yaw);
      final double ry = dx * math.sin(yaw) + dy * math.cos(yaw);
      final double depth = ry * math.cos(pitch) + dz * math.sin(pitch);
      final double up = -ry * math.sin(pitch) + dz * math.cos(pitch);
      final double d = math.max(dist + depth, 0.1);
      final double scale = focal / d;
      return origin + Offset(rx * scale, -up * scale);
    }

    // Centre the projection in the viewport: the camera is aimed at the land
    // centre, but the tilt leaves the scene off-centre without this nudge.
    double minPx = double.infinity;
    double minPy = double.infinity;
    double maxPx = double.negativeInfinity;
    double maxPy = double.negativeInfinity;
    for (final Point3 point in <Point3>[
      ...groundCorners,
      for (final SceneFace face in scene.faces) ...face.points,
    ]) {
      final Offset offset = project(point);
      minPx = math.min(minPx, offset.dx);
      minPy = math.min(minPy, offset.dy);
      maxPx = math.max(maxPx, offset.dx);
      maxPy = math.max(maxPy, offset.dy);
    }
    final double contentW = math.max(maxPx - minPx, 1);
    final double contentH = math.max(maxPy - minPy, 1);
    final double fit = math.min(
      1.0,
      math.min(size.width * 0.94 / contentW, size.height * 0.94 / contentH),
    );

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(fit);
    canvas.translate(-(minPx + maxPx) / 2, -(minPy + maxPy) / 2);

    // The land is one large polygon whose centroid depth says nothing about the
    // walls standing on it, so it is painted first instead of depth sorted.
    canvas.drawPath(
      _pathFor(groundCorners, project),
      Paint()..color = const Color(0xFFB7C9A0),
    );

    final List<_ProjectedFace> faces = <_ProjectedFace>[
      for (final SceneFace face in scene.faces)
        _ProjectedFaceBuilder(face, project, cx, cy).build(),
    ];

    // Floors and site patches always lie under the walls, so they are grouped
    // first; inside a group the far faces are painted before the near ones.
    int rank(SceneFace face) => switch (face.kind) {
          FaceKind.ground || FaceKind.site || FaceKind.floor => 0,
          FaceKind.wall || FaceKind.glass => 1,
        };
    faces.sort((_ProjectedFace a, _ProjectedFace b) {
      final int byRank = rank(a.face).compareTo(rank(b.face));
      if (byRank != 0) return byRank;
      return b.depth.compareTo(a.depth);
    });

    for (final _ProjectedFace item in faces) {
      final double shade = _shade(item.face.normal);
      final Color color = Color.lerp(
        Colors.black,
        item.face.color,
        shade,
      )!;

      canvas.drawPath(
        item.path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = item.face.kind == FaceKind.glass
              ? color.withValues(alpha: 0.55)
              : color,
      );
      if (item.face.kind == FaceKind.wall ||
          item.face.kind == FaceKind.ground) {
        canvas.drawPath(
          item.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7
            ..color = outline.withValues(alpha: 0.35),
        );
      }
    }
    canvas.restore();
  }

  (double, double) _center() {
    final (double minX, double minY, double maxX, double maxY) =
        _groundBounds();
    return ((minX + maxX) / 2, (minY + maxY) / 2);
  }

  (double, double, double, double) _groundBounds() {
    if (groundCorners.isEmpty) return (0, 0, 0, 0);
    double minX = groundCorners.first.x;
    double minY = groundCorners.first.y;
    double maxX = minX;
    double maxY = minY;
    for (final Point3 corner in groundCorners) {
      minX = math.min(minX, corner.x);
      minY = math.min(minY, corner.y);
      maxX = math.max(maxX, corner.x);
      maxY = math.max(maxY, corner.y);
    }
    return (minX, minY, maxX, maxY);
  }

  double _shade(Point3 normal) {
    final double lambert = normal.x * _light.x +
        normal.y * _light.y +
        normal.z * _light.z;
    return (0.55 + 0.45 * lambert.abs()).clamp(0.35, 1.0);
  }

  @override
  bool shouldRepaint(Scene3DPainter oldDelegate) =>
      oldDelegate.yaw != yaw ||
      oldDelegate.pitch != pitch ||
      oldDelegate.zoom != zoom ||
      oldDelegate.scene != scene ||
      oldDelegate.background != background;
}

class _ProjectedFace {
  const _ProjectedFace({
    required this.face,
    required this.path,
    required this.depth,
  });

  final SceneFace face;
  final Path path;
  final double depth;
}

class _ProjectedFaceBuilder {
  _ProjectedFaceBuilder(this.face, this.project, this.cx, this.cy);

  final SceneFace face;
  final Offset Function(Point3 point) project;
  final double cx;
  final double cy;

  _ProjectedFace build() {
    double depth = 0;
    for (final Point3 point in face.points) {
      depth += point.y - cy;
    }
    return _ProjectedFace(
      face: face,
      path: _pathFor(face.points, project),
      depth: depth / face.points.length,
    );
  }
}

Path _pathFor(List<Point3> points, Offset Function(Point3) project) {
  final Path path = Path();
  for (int i = 0; i < points.length; i++) {
    final Offset offset = project(points[i]);
    if (i == 0) {
      path.moveTo(offset.dx, offset.dy);
    } else {
      path.lineTo(offset.dx, offset.dy);
    }
  }
  return path..close();
}
