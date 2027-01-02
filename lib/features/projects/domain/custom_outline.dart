import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show immutable;

import '../../../core/geometry/plot_geometry.dart';

/// Compass direction of one side of a custom outline.
enum CompassSide {
  north('N'),
  east('E'),
  south('S'),
  west('W');

  const CompassSide(this.shortLabel);

  /// Compact label shown on the direction picker.
  final String shortLabel;

  /// Arabic initial for the direction picker, so the compass row reads
  /// ش/ق/ج/غ instead of N/E/S/W in an Arabic interface.
  String get arabicShortLabel => switch (this) {
    CompassSide.north => 'ش',
    CompassSide.east => 'ق',
    CompassSide.south => 'ج',
    CompassSide.west => 'غ',
  };

  String get label => switch (this) {
    CompassSide.north => 'North',
    CompassSide.east => 'East',
    CompassSide.south => 'South',
    CompassSide.west => 'West',
  };

  /// Unit vector in plan coordinates, where y grows southwards.
  (double, double) get step => switch (this) {
    CompassSide.north => (0, -1),
    CompassSide.east => (1, 0),
    CompassSide.south => (0, 1),
    CompassSide.west => (-1, 0),
  };
}

/// One entered side: a direction and a length in metres.
@immutable
class OutlineSide {
  const OutlineSide({required this.direction, required this.lengthMeters});

  final CompassSide direction;
  final double lengthMeters;

  OutlineSide copyWith({CompassSide? direction, double? lengthMeters}) =>
      OutlineSide(
        direction: direction ?? this.direction,
        lengthMeters: lengthMeters ?? this.lengthMeters,
      );
}

/// Outcome of turning entered sides into a closed outline.
class OutlineResult {
  const OutlineResult({
    required this.points,
    required this.gapMeters,
    this.error,
  });

  /// Corners in drawing order, starting at the origin. Empty when invalid.
  final List<PlotPoint> points;

  /// Distance between the last corner and the start: 0 for a closed shape.
  final double gapMeters;

  /// English explanation when [isValid] is false; the UI translates it.
  final String? error;

  bool get isValid => error == null && points.length >= 3;

  static const OutlineResult empty = OutlineResult(
    points: <PlotPoint>[],
    gapMeters: 0,
  );
}

/// Builds a land outline from side lengths entered direction by direction.
///
/// This is how a plot is usually described on a deed: "40 m north, 30 m east,
/// 40 m south, 30 m west". Walking the sides must return to the starting
/// corner, which is the check most typos fail; the shoelace area then comes
/// from [LandPlot.polygon] like any drawn boundary.
class CustomOutline {
  const CustomOutline._();

  /// How far the last corner may sit from the start, in metres.
  static const double defaultToleranceMeters = 0.05;

  /// Four north/east/south/west sides, the shape most plots start from.
  static List<OutlineSide> rectangleSides({
    double north = 30,
    double east = 20,
    double south = 30,
    double west = 20,
  }) => <OutlineSide>[
    OutlineSide(direction: CompassSide.north, lengthMeters: north),
    OutlineSide(direction: CompassSide.east, lengthMeters: east),
    OutlineSide(direction: CompassSide.south, lengthMeters: south),
    OutlineSide(direction: CompassSide.west, lengthMeters: west),
  ];

  static OutlineResult build(
    List<OutlineSide> sides, {
    double toleranceMeters = defaultToleranceMeters,
  }) {
    if (sides.length < 3) {
      return const OutlineResult(
        points: <PlotPoint>[],
        gapMeters: 0,
        error: 'Add at least three sides.',
      );
    }
    if (sides.any((OutlineSide side) => side.lengthMeters <= 0)) {
      return const OutlineResult(
        points: <PlotPoint>[],
        gapMeters: 0,
        error: 'Every side needs a length greater than zero.',
      );
    }

    double x = 0;
    double y = 0;
    final List<PlotPoint> points = <PlotPoint>[const PlotPoint(x: 0, y: 0)];
    for (final OutlineSide side in sides) {
      final (double dx, double dy) = side.direction.step;
      x += dx * side.lengthMeters;
      y += dy * side.lengthMeters;
      points.add(PlotPoint(x: x, y: y));
    }

    // The walk ends where it started; drop the duplicated closing corner.
    final PlotPoint closing = points.removeLast();
    final double gap = _distance(closing, const PlotPoint(x: 0, y: 0));
    final List<PlotPoint> normalized = normalizePolygon(points);
    final double area = polygonAreaSqm(normalized);

    if (gap > toleranceMeters) {
      return OutlineResult(
        points: const <PlotPoint>[],
        gapMeters: gap,
        error:
            'The outline does not close: it ends {0} m away from the start. '
            'Check the side lengths.',
      );
    }
    if (area < 1) {
      return const OutlineResult(
        points: <PlotPoint>[],
        gapMeters: 0,
        error: 'The outline encloses no usable area.',
      );
    }
    return OutlineResult(points: normalized, gapMeters: 0);
  }

  static double _distance(PlotPoint a, PlotPoint b) {
    final double dx = a.x - b.x;
    final double dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}
