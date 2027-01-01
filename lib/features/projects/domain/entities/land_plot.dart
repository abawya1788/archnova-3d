import 'package:material_ui/material_ui.dart' show immutable;

import '../../../../core/geometry/plot_geometry.dart';

/// How the plot boundary was captured.
enum PlotShapeType {
  rectangle,
  polygon;

  static PlotShapeType fromDb(String? value) =>
      value == polygon.dbValue ? polygon : rectangle;

  String get dbValue => name;

  String get label => switch (this) {
        PlotShapeType.rectangle => 'Rectangle',
        PlotShapeType.polygon => 'Free polygon',
      };
}

/// The mandatory land boundary of a project.
///
/// A project cannot exist without one: the database enforces the same rule with
/// a deferred constraint trigger, and the RPC that creates a project writes the
/// project and its plot in a single transaction.
@immutable
class LandPlot {
  const LandPlot({
    required this.shapeType,
    required this.areaSqm,
    required this.perimeterMeters,
    this.widthMeters,
    this.lengthMeters,
    this.points = const <PlotPoint>[],
  });

  /// Rectangular plot defined by two dimensions.
  factory LandPlot.rectangle({
    required double widthMeters,
    required double lengthMeters,
  }) {
    return LandPlot(
      shapeType: PlotShapeType.rectangle,
      widthMeters: widthMeters,
      lengthMeters: lengthMeters,
      areaSqm: rectangleAreaSqm(widthMeters, lengthMeters),
      perimeterMeters: rectanglePerimeterMeters(widthMeters, lengthMeters),
    );
  }

  /// Irregular plot drawn corner by corner on the editor grid.
  factory LandPlot.polygon(List<PlotPoint> points) {
    final List<PlotPoint> normalized = normalizePolygon(points);
    final PlotBounds bounds = PlotBounds.of(normalized);
    return LandPlot(
      shapeType: PlotShapeType.polygon,
      points: List<PlotPoint>.unmodifiable(normalized),
      widthMeters: bounds.width,
      lengthMeters: bounds.height,
      areaSqm: polygonAreaSqm(normalized),
      perimeterMeters: polygonPerimeterMeters(normalized),
    );
  }

  /// Rebuilds a plot from a database row without recomputing measurements, so
  /// the client always agrees with what the server validated and stored.
  factory LandPlot.fromStored({
    required PlotShapeType shapeType,
    required double areaSqm,
    required double perimeterMeters,
    double? widthMeters,
    double? lengthMeters,
    List<PlotPoint> points = const <PlotPoint>[],
  }) {
    return LandPlot(
      shapeType: shapeType,
      areaSqm: areaSqm,
      perimeterMeters: perimeterMeters,
      widthMeters: widthMeters,
      lengthMeters: lengthMeters,
      points: List<PlotPoint>.unmodifiable(points),
    );
  }

  final PlotShapeType shapeType;

  /// Stored area in m², computed with the shoelace formula for polygons.
  final double areaSqm;

  /// Closed perimeter in metres.
  final double perimeterMeters;

  /// Bounding width/height in metres (exact dimensions for rectangles).
  final double? widthMeters;
  final double? lengthMeters;

  /// Corners in metres, in drawing order. Empty for rectangles.
  final List<PlotPoint> points;

  bool get isPolygon => shapeType == PlotShapeType.polygon;

  /// Boundary corners in metres, in drawing order, with the origin at the
  /// plot's own top-left. Rectangles are expanded from their dimensions so the
  /// room editor and the rules engine see one representation.
  List<PlotPoint> get corners {
    if (isPolygon && points.length >= 3) return points;
    final double width = widthMeters ?? 0;
    final double length = lengthMeters ?? 0;
    if (width <= 0 || length <= 0) return const <PlotPoint>[];
    return <PlotPoint>[
      const PlotPoint(x: 0, y: 0),
      PlotPoint(x: width, y: 0),
      PlotPoint(x: width, y: length),
      PlotPoint(x: 0, y: length),
    ];
  }

  bool get isValid {
    if (areaSqm <= 0) return false;
    if (isPolygon) return points.length >= 3;
    return (widthMeters ?? 0) > 0 && (lengthMeters ?? 0) > 0;
  }

  String get shapeLabel => isPolygon
      ? '${PlotShapeType.polygon.label} · ${points.length} corners'
      : PlotShapeType.rectangle.label;

  /// Compact "32 × 45 m" style label used on cards and summaries.
  String get dimensionsLabel {
    final String width = (widthMeters ?? 0).toStringAsFixed(1);
    final String length = (lengthMeters ?? 0).toStringAsFixed(1);
    return '${_trim(width)} × ${_trim(length)} m';
  }

  /// Payload sent to the `create_project_with_plot` RPC.
  List<Map<String, dynamic>>? get polygonPointsJson =>
      isPolygon ? points.map((PlotPoint point) => point.toJson()).toList() : null;

  static String _trim(String value) =>
      value.endsWith('.0') ? value.substring(0, value.length - 2) : value;
}
