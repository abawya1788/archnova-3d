import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show immutable;

import '../../../core/geometry/plot_geometry.dart';
import 'custom_outline.dart' show CompassSide;

/// One side of a surveyed boundary: a bearing, a length, and the angle by which
/// the side leans off that bearing.
///
/// A deed usually says "20 m north", which is [deviationDegrees] = 0. When the
/// wall is not square to the compass the surveyor writes "N 12°30′ E", i.e. a
/// bearing 12.5° east of north: [direction] stays north and the deviation
/// rotates the side toward the next cardinal clockwise (north → east → south →
/// west).
@immutable
class SurveySide {
  const SurveySide({
    required this.direction,
    required this.lengthMeters,
    this.deviationDegrees = 0,
  });

  final CompassSide direction;
  final double lengthMeters;

  /// Degrees off [direction], 0 to 89.99, positive toward the next cardinal.
  final double deviationDegrees;

  static const double maxDeviationDegrees = 89.99;

  double get _radians => deviationDegrees * math.pi / 180;

  /// Eastward projection of the side in metres.
  double get deltaX => switch (direction) {
    CompassSide.north => math.sin(_radians) * lengthMeters,
    CompassSide.east => math.cos(_radians) * lengthMeters,
    CompassSide.south => -math.sin(_radians) * lengthMeters,
    CompassSide.west => -math.cos(_radians) * lengthMeters,
  };

  /// Northward projection of the side in metres (plan coordinates: y grows
  /// north, matching [LandPlot.corners]).
  double get deltaY => switch (direction) {
    CompassSide.north => math.cos(_radians) * lengthMeters,
    CompassSide.east => -math.sin(_radians) * lengthMeters,
    CompassSide.south => -math.cos(_radians) * lengthMeters,
    CompassSide.west => math.sin(_radians) * lengthMeters,
  };

  /// How far the side runs along its own compass axis, always positive.
  double get spanMeters => math.sqrt(deltaX * deltaX + deltaY * deltaY);

  /// `N 12.5° E`, or just `N` when the side sits on the compass.
  String get bearingLabel {
    if (deviationDegrees <= 0) return direction.shortLabel;
    final String toward = switch (direction) {
      CompassSide.north => CompassSide.east.shortLabel,
      CompassSide.east => CompassSide.south.shortLabel,
      CompassSide.south => CompassSide.west.shortLabel,
      CompassSide.west => CompassSide.north.shortLabel,
    };
    return '${direction.shortLabel} ${deviationDegrees.toStringAsFixed(1)}° '
        '$toward';
  }

  SurveySide copyWith({
    CompassSide? direction,
    double? lengthMeters,
    double? deviationDegrees,
  }) => SurveySide(
    direction: direction ?? this.direction,
    lengthMeters: lengthMeters ?? this.lengthMeters,
    deviationDegrees: deviationDegrees ?? this.deviationDegrees,
  );
}

/// Outcome of turning surveyed sides (or corner coordinates) into a boundary.
@immutable
class SurveyResult {
  const SurveyResult({
    required this.points,
    required this.surveyedCorners,
    required this.gapMeters,
    required this.areaSqm,
    required this.perimeterMeters,
    required this.angles,
    this.northTotal = 0,
    this.southTotal = 0,
    this.eastTotal = 0,
    this.westTotal = 0,
    this.error,
    this.errorKey,
    this.errorValues = const <String>[],
  });

  /// Closed boundary, shifted into the first quadrant so it can be saved and
  /// drawn exactly like a traced polygon.
  final List<PlotPoint> points;

  /// The same corners in survey coordinates: the first corner is (0, 0),
  /// east is +x and north is +y.
  final List<PlotPoint> surveyedCorners;

  /// Distance between the last corner and the first, in metres.
  final double gapMeters;

  /// Shoelace area in m².
  final double areaSqm;

  /// Closed perimeter in metres.
  final double perimeterMeters;

  /// Interior angle at every corner, in degrees (reflex corners read above 180).
  final List<double> angles;

  /// Sum of the northward legs, and its three counterparts, in metres.
  final double northTotal;
  final double southTotal;
  final double eastTotal;
  final double westTotal;

  /// English sentence for the first problem found, numbers already filled in.
  final String? error;

  /// Dictionary key for [error] with `{0}`, `{1}` … placeholders, so the same
  /// sentence can be printed in Arabic instead of being translated verbatim.
  final String? errorKey;

  /// Values for the [errorKey] placeholders, in order.
  final List<String> errorValues;

  /// [error] in the language [translate] speaks, or `null` when the traverse is
  /// valid.
  String? localisedError(String Function(String) translate) {
    final String? key = errorKey;
    if (key == null) return error;
    String text = translate(key);
    for (int index = 0; index < errorValues.length; index++) {
      text = text.replaceAll('{$index}', errorValues[index]);
    }
    return text;
  }

  bool get isClosed => gapMeters <= SurveyOutline.toleranceMeters;

  bool get isValid => error == null && points.length >= 3 && isClosed;

  /// Sum of the interior angles a valid traverse must produce, `(n-2)×180°`.
  double get anglesTotal =>
      angles.fold<double>(0, (double a, double b) => a + b);

  double get expectedAnglesTotal =>
      angles.isEmpty ? 0 : (angles.length - 2) * 180.0;

  /// `90.0°` values for the corner chips.
  List<String> get angleLabels => <String>[
    for (final double a in angles) '${a.toStringAsFixed(1)}°',
  ];

  static const SurveyResult empty = SurveyResult(
    points: <PlotPoint>[],
    surveyedCorners: <PlotPoint>[],
    gapMeters: 0,
    areaSqm: 0,
    perimeterMeters: 0,
    angles: <double>[],
  );
}

/// Survey-grade boundary maths: bearings with optional deviation, corner
/// coordinates, closure, area, perimeter and corner angles.
///
/// The closure tolerance is 1 cm, tighter than the 5 cm used by the quick
/// "custom sides" entry: a surveyed traverse is expected to close on the peg.
class SurveyOutline {
  const SurveyOutline._();

  static const double toleranceMeters = 0.01;

  /// Largest number of corners the editor offers.
  static const int maxSides = 12;

  /// The worked example shown in the UI: a 244 m² L-shaped plot whose sides
  /// add up to 20 m north, 15 m east, 12 m south, 7 m west, 8 m south and 8 m
  /// west.
  static List<SurveySide> lShapeExample() => const <SurveySide>[
    SurveySide(direction: CompassSide.north, lengthMeters: 20),
    SurveySide(direction: CompassSide.east, lengthMeters: 15),
    SurveySide(direction: CompassSide.south, lengthMeters: 12),
    SurveySide(direction: CompassSide.west, lengthMeters: 7),
    SurveySide(direction: CompassSide.south, lengthMeters: 8),
    SurveySide(direction: CompassSide.west, lengthMeters: 8),
  ];

  /// The same L as a coordinate traverse, with the closing row repeated: six
  /// corners plus the return to the first peg.
  static List<PlotPoint> lShapeCorners() => const <PlotPoint>[
    PlotPoint(x: 0, y: 0),
    PlotPoint(x: 0, y: 20),
    PlotPoint(x: 15, y: 20),
    PlotPoint(x: 15, y: 8),
    PlotPoint(x: 8, y: 8),
    PlotPoint(x: 8, y: 0),
    PlotPoint(x: 0, y: 0),
  ];

  /// Walks [sides] from (0, 0) and measures the resulting traverse.
  static SurveyResult build(
    List<SurveySide> sides, {
    double toleranceMeters = toleranceMeters,
  }) {
    if (sides.length < 3) {
      return const SurveyResult(
        points: <PlotPoint>[],
        surveyedCorners: <PlotPoint>[],
        gapMeters: 0,
        areaSqm: 0,
        perimeterMeters: 0,
        angles: <double>[],
        error: 'Add at least three sides.',
      );
    }
    if (sides.any((SurveySide side) => side.lengthMeters <= 0)) {
      return const SurveyResult(
        points: <PlotPoint>[],
        surveyedCorners: <PlotPoint>[],
        gapMeters: 0,
        areaSqm: 0,
        perimeterMeters: 0,
        angles: <double>[],
        error: 'Every side needs a length greater than zero.',
      );
    }
    if (sides.any(
      (SurveySide side) =>
          side.deviationDegrees < 0 ||
          side.deviationDegrees > SurveySide.maxDeviationDegrees,
    )) {
      return const SurveyResult(
        points: <PlotPoint>[],
        surveyedCorners: <PlotPoint>[],
        gapMeters: 0,
        areaSqm: 0,
        perimeterMeters: 0,
        angles: <double>[],
        error: 'A deviation angle must stay between 0° and 89.99°.',
      );
    }

    double x = 0;
    double y = 0;
    double north = 0;
    double south = 0;
    double east = 0;
    double west = 0;
    final List<PlotPoint> corners = <PlotPoint>[const PlotPoint(x: 0, y: 0)];

    for (final SurveySide side in sides) {
      x += side.deltaX;
      y += side.deltaY;
      corners.add(PlotPoint(x: x, y: y));
      switch (side.direction) {
        case CompassSide.north:
          north += side.spanMeters;
        case CompassSide.south:
          south += side.spanMeters;
        case CompassSide.east:
          east += side.spanMeters;
        case CompassSide.west:
          west += side.spanMeters;
      }
    }

    corners.removeLast();
    final double gap = math.sqrt(x * x + y * y);

    return _measure(
      corners: corners,
      gapMeters: gap,
      toleranceMeters: toleranceMeters,
      northTotal: north,
      southTotal: south,
      eastTotal: east,
      westTotal: west,
    );
  }

  /// Measures a boundary given as a coordinate table.
  ///
  /// The table is read as a traverse: the last row is expected to come back to
  /// the first corner, which is how a coordinate list is written on a deed and
  /// the only way a closing error can be measured at all. The closing row is
  /// dropped from [SurveyResult.points] once it is within [toleranceMeters];
  /// further away it is reported as an open traverse with the distance shown.
  static SurveyResult fromCoordinates(
    List<PlotPoint> corners, {
    double toleranceMeters = toleranceMeters,
  }) {
    final List<PlotPoint> cleaned = List<PlotPoint>.of(corners);
    final double gap = cleaned.length >= 2
        ? cleaned.first.distanceTo(cleaned.last)
        : 0;
    if (cleaned.length >= 4 && gap <= toleranceMeters) {
      cleaned.removeLast();
    }

    if (cleaned.length < 3) {
      return SurveyResult(
        points: const <PlotPoint>[],
        surveyedCorners: List<PlotPoint>.unmodifiable(cleaned),
        gapMeters: gap,
        areaSqm: 0,
        perimeterMeters: 0,
        angles: const <double>[],
        error: 'Add at least three corners.',
      );
    }
    if (cleaned.length > maxSides) {
      return const SurveyResult(
        points: <PlotPoint>[],
        surveyedCorners: <PlotPoint>[],
        gapMeters: 0,
        areaSqm: 0,
        perimeterMeters: 0,
        angles: <double>[],
        error: 'A boundary can have at most 12 corners.',
      );
    }

    double north = 0;
    double south = 0;
    double east = 0;
    double west = 0;
    for (int i = 0; i < cleaned.length; i++) {
      final PlotPoint a = cleaned[i];
      final PlotPoint b = cleaned[(i + 1) % cleaned.length];
      final double dx = b.x - a.x;
      final double dy = b.y - a.y;
      // In coordinate mode the axis totals are the net travel per direction.
      if (dy > 0) north += dy;
      if (dy < 0) south -= dy;
      if (dx > 0) east += dx;
      if (dx < 0) west -= dx;
    }

    return _measure(
      corners: cleaned,
      gapMeters: gap,
      toleranceMeters: toleranceMeters,
      northTotal: north,
      southTotal: south,
      eastTotal: east,
      westTotal: west,
    );
  }

  static SurveyResult _measure({
    required List<PlotPoint> corners,
    required double gapMeters,
    required double toleranceMeters,
    required double northTotal,
    required double southTotal,
    required double eastTotal,
    required double westTotal,
  }) {
    final List<PlotPoint> shape = normalizePolygon(<PlotPoint>[
      for (final PlotPoint point in corners)
        if (point.x.isFinite && point.y.isFinite) point,
    ], tolerance: toleranceMeters);
    if (shape.length < 3) {
      return const SurveyResult(
        points: <PlotPoint>[],
        surveyedCorners: <PlotPoint>[],
        gapMeters: 0,
        areaSqm: 0,
        perimeterMeters: 0,
        angles: <double>[],
        error: 'The boundary needs at least three real corners.',
        errorKey: 'The boundary needs at least three real corners.',
      );
    }

    final double area = polygonAreaSqm(shape);
    final List<double> angles = interiorAngles(shape);

    SurveyResult fail(
      String message, [
      String? key,
      List<String> values = const <String>[],
    ]) => SurveyResult(
      points: const <PlotPoint>[],
      surveyedCorners: List<PlotPoint>.unmodifiable(shape),
      gapMeters: gapMeters,
      areaSqm: area,
      perimeterMeters: polygonPerimeterMeters(shape),
      angles: angles,
      northTotal: northTotal,
      southTotal: southTotal,
      eastTotal: eastTotal,
      westTotal: westTotal,
      error: message,
      errorKey: key,
      errorValues: values,
    );

    // A traverse that misses by more than the tolerance is diagnosed by axis
    // first: "north does not add up to south" is the sentence a surveyor
    // expects, and it points at the leg that is wrong.
    if (gapMeters > toleranceMeters) {
      final double northSouth = (northTotal - southTotal).abs();
      final double eastWest = (eastTotal - westTotal).abs();
      if (northSouth > toleranceMeters &&
          northSouth >= eastWest - toleranceMeters) {
        return fail(
          'The north sides add up to ${_m(northTotal)} m but the south sides '
          'add up to ${_m(southTotal)} m — ${_m(northSouth)} m is missing '
          'before the boundary closes.',
          'The north sides add up to {0} m but the south sides add up to {1} m '
          '— {2} m is missing before the boundary closes.',
          <String>[_m(northTotal), _m(southTotal), _m(northSouth)],
        );
      }
      if (eastWest > toleranceMeters) {
        return fail(
          'The east sides add up to ${_m(eastTotal)} m but the west sides add '
          'up to ${_m(westTotal)} m — ${_m(eastWest)} m is missing before the '
          'boundary closes.',
          'The east sides add up to {0} m but the west sides add up to {1} m — '
          '{2} m is missing before the boundary closes.',
          <String>[_m(eastTotal), _m(westTotal), _m(eastWest)],
        );
      }
      return fail(
        'The boundary is not closed: the last corner sits ${_m(gapMeters)} m '
        'from the first.',
        'The boundary is not closed: the last corner sits {0} m from the first.',
        <String>[_m(gapMeters)],
      );
    }

    if (area < 1) {
      return fail(
        'The outline encloses no usable area.',
        'The outline encloses no usable area.',
      );
    }
    if (polygonSelfIntersects(shape)) {
      return fail(
        'Two sides cross each other — check the order of the corners.',
        'Two sides cross each other — check the order of the corners.',
      );
    }

    final PlotBounds bounds = PlotBounds.of(shape);
    final List<PlotPoint> placed = <PlotPoint>[
      for (final PlotPoint point in shape)
        PlotPoint(x: point.x - bounds.minX, y: point.y - bounds.minY),
    ];

    return SurveyResult(
      points: List<PlotPoint>.unmodifiable(placed),
      surveyedCorners: List<PlotPoint>.unmodifiable(shape),
      gapMeters: gapMeters,
      areaSqm: area,
      perimeterMeters: polygonPerimeterMeters(shape),
      angles: angles,
      northTotal: northTotal,
      southTotal: southTotal,
      eastTotal: eastTotal,
      westTotal: westTotal,
    );
  }

  static String _m(double value) => value.toStringAsFixed(2);
}

/// Interior angle at every corner of [points], in degrees.
///
/// Reflex corners read above 180°, so a valid polygon always sums to
/// `(n-2) × 180°` — the check printed next to the area in the editor.
List<double> interiorAngles(List<PlotPoint> points) {
  final int n = points.length;
  if (n < 3) return const <double>[];

  double signed = 0;
  for (int i = 0; i < n; i++) {
    final PlotPoint a = points[i];
    final PlotPoint b = points[(i + 1) % n];
    signed += a.x * b.y - b.x * a.y;
  }
  final bool counterClockwise = signed >= 0;

  final List<double> angles = <double>[];
  for (int i = 0; i < n; i++) {
    final PlotPoint previous = points[(i - 1 + n) % n];
    final PlotPoint corner = points[i];
    final PlotPoint next = points[(i + 1) % n];

    final double ax = previous.x - corner.x;
    final double ay = previous.y - corner.y;
    final double bx = next.x - corner.x;
    final double by = next.y - corner.y;

    final double dot = ax * bx + ay * by;
    final double cross = ax * by - ay * bx;
    final double smaller = math.atan2(cross.abs(), dot) * 180 / math.pi;
    final bool reflex = counterClockwise ? cross > 0 : cross < 0;
    angles.add(reflex ? 360 - smaller : smaller);
  }
  return angles;
}

/// True when two non-adjacent sides of [points] cross.
///
/// A crossed boundary still has a shoelace area, so the editor has to reject it
/// explicitly instead of saving a bow-tie as a plot.
bool polygonSelfIntersects(List<PlotPoint> points) {
  final int n = points.length;
  if (n < 4) return false;

  for (int i = 0; i < n; i++) {
    final PlotPoint a1 = points[i];
    final PlotPoint a2 = points[(i + 1) % n];
    for (int j = i + 1; j < n; j++) {
      // Neighbouring sides share a corner by definition.
      if (j == i || (j + 1) % n == i || (i + 1) % n == j) continue;
      final PlotPoint b1 = points[j];
      final PlotPoint b2 = points[(j + 1) % n];
      if (_segmentsIntersect(a1, a2, b1, b2)) return true;
    }
  }
  return false;
}

bool _segmentsIntersect(
  PlotPoint p1,
  PlotPoint p2,
  PlotPoint p3,
  PlotPoint p4,
) {
  double orientation(PlotPoint a, PlotPoint b, PlotPoint c) =>
      (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);

  final double d1 = orientation(p3, p4, p1);
  final double d2 = orientation(p3, p4, p2);
  final double d3 = orientation(p1, p2, p3);
  final double d4 = orientation(p1, p2, p4);

  const double epsilon = 1e-9;
  if (((d1 > epsilon && d2 < -epsilon) || (d1 < -epsilon && d2 > epsilon)) &&
      ((d3 > epsilon && d4 < -epsilon) || (d3 < -epsilon && d4 > epsilon))) {
    return true;
  }

  bool onSegment(PlotPoint a, PlotPoint b, PlotPoint c) =>
      math.min(a.x, b.x) - epsilon <= c.x &&
      c.x <= math.max(a.x, b.x) + epsilon &&
      math.min(a.y, b.y) - epsilon <= c.y &&
      c.y <= math.max(a.y, b.y) + epsilon;

  if (d1.abs() <= epsilon && onSegment(p3, p4, p1)) return true;
  if (d2.abs() <= epsilon && onSegment(p3, p4, p2)) return true;
  if (d3.abs() <= epsilon && onSegment(p1, p2, p3)) return true;
  if (d4.abs() <= epsilon && onSegment(p1, p2, p4)) return true;
  return false;
}
