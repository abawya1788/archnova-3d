import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show immutable;

/// A point on a land plot, in metres, relative to the plot's own origin.
///
/// Kept free of Flutter geometry types so it can travel between the domain,
/// the database (`jsonb`) and the editor canvas unchanged.
@immutable
class PlotPoint {
  const PlotPoint({required this.x, required this.y});

  final double x;
  final double y;

  PlotPoint copyWith({double? x, double? y}) =>
      PlotPoint(x: x ?? this.x, y: y ?? this.y);

  double distanceTo(PlotPoint other) =>
      math.sqrt(math.pow(x - other.x, 2) + math.pow(y - other.y, 2));

  bool isWithin(PlotPoint other, double tolerance) =>
      distanceTo(other) <= tolerance;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'x': double.parse(x.toStringAsFixed(2)),
        'y': double.parse(y.toStringAsFixed(2)),
      };

  factory PlotPoint.fromJson(Map<String, dynamic> json) => PlotPoint(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
      );

  @override
  bool operator ==(Object other) =>
      other is PlotPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'PlotPoint($x, $y)';
}

/// Axis-aligned bounds of a polygon, used to scale previews.
@immutable
class PlotBounds {
  const PlotBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  factory PlotBounds.of(List<PlotPoint> points) {
    if (points.isEmpty) {
      return const PlotBounds(minX: 0, minY: 0, maxX: 0, maxY: 0);
    }
    double minX = points.first.x;
    double minY = points.first.y;
    double maxX = points.first.x;
    double maxY = points.first.y;
    for (final PlotPoint point in points) {
      minX = math.min(minX, point.x);
      minY = math.min(minY, point.y);
      maxX = math.max(maxX, point.x);
      maxY = math.max(maxY, point.y);
    }
    return PlotBounds(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
  }

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  double get width => maxX - minX;
  double get height => maxY - minY;
}

/// Shoelace (Gauss) area of a polygon, always positive.
///
/// The polygon is implicitly closed, so the last point joins the first.
double polygonAreaSqm(List<PlotPoint> points) {
  if (points.length < 3) return 0;

  double sum = 0;
  for (int i = 0; i < points.length; i++) {
    final PlotPoint current = points[i];
    final PlotPoint next = points[(i + 1) % points.length];
    sum += current.x * next.y - next.x * current.y;
  }
  return sum.abs() / 2;
}

/// Closed perimeter of a polygon in metres.
double polygonPerimeterMeters(List<PlotPoint> points) {
  if (points.length < 2) return 0;

  double perimeter = 0;
  for (int i = 0; i < points.length; i++) {
    perimeter += points[i].distanceTo(points[(i + 1) % points.length]);
  }
  return perimeter;
}

double rectangleAreaSqm(double widthMeters, double lengthMeters) =>
    widthMeters * lengthMeters;

double rectanglePerimeterMeters(double widthMeters, double lengthMeters) =>
    2 * (widthMeters + lengthMeters);

/// Drops repeated points and the duplicated closing point so the shoelace sum
/// never counts a zero-length edge.
List<PlotPoint> normalizePolygon(
  List<PlotPoint> points, {
  double tolerance = 0.05,
}) {
  final List<PlotPoint> cleaned = <PlotPoint>[];
  for (final PlotPoint point in points) {
    if (cleaned.isEmpty || !cleaned.last.isWithin(point, tolerance)) {
      cleaned.add(point);
    }
  }
  while (cleaned.length > 2 && cleaned.first.isWithin(cleaned.last, tolerance)) {
    cleaned.removeLast();
  }
  return cleaned;
}

/// Rounds a coordinate to the editor's snap grid (0.5 m by default).
double snapToGrid(double value, {double step = 0.5}) =>
    (value / step).roundToDouble() * step;

/// Shortest distance from [point] to the segment a-b.
double distanceToSegment(PlotPoint point, PlotPoint a, PlotPoint b) {
  final double dx = b.x - a.x;
  final double dy = b.y - a.y;
  final double lengthSquared = dx * dx + dy * dy;

  if (lengthSquared == 0) return point.distanceTo(a);

  double t = ((point.x - a.x) * dx + (point.y - a.y) * dy) / lengthSquared;
  t = t.clamp(0.0, 1.0);

  return math.sqrt(
    math.pow(point.x - (a.x + t * dx), 2) +
        math.pow(point.y - (a.y + t * dy), 2),
  );
}

/// Distance from [point] to the nearest polygon edge (0 when on the boundary).
double distanceToPolygonBoundary(List<PlotPoint> polygon, PlotPoint point) {
  if (polygon.length < 2) return double.infinity;

  double best = double.infinity;
  for (int i = 0; i < polygon.length; i++) {
    final PlotPoint a = polygon[i];
    final PlotPoint b = polygon[(i + 1) % polygon.length];
    final double distance = distanceToSegment(point, a, b);
    if (distance < best) best = distance;
  }
  return best;
}

/// Ray-casting containment test in plot metres. Points exactly on the boundary
/// count as inside, which is what the room rules expect.
bool polygonContainsPoint(List<PlotPoint> polygon, PlotPoint point) {
  if (polygon.length < 3) return false;
  if (distanceToPolygonBoundary(polygon, point) <= 1e-9) return true;

  bool inside = false;
  for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final PlotPoint current = polygon[i];
    final PlotPoint previous = polygon[j];

    final bool straddles = (current.y > point.y) != (previous.y > point.y);
    if (!straddles) continue;

    final double t = (point.y - current.y) / (previous.y - current.y);
    final double intersectionX = current.x + t * (previous.x - current.x);
    if (point.x < intersectionX) inside = !inside;
  }
  return inside;
}
