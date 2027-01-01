import '../../../../core/geometry/plot_geometry.dart';
import '../../../design/domain/entities/floor_plan.dart';
import '../../domain/entities/land_plot.dart';
import '../../domain/entities/project.dart';

/// Columns requested from PostgREST, including the mandatory 1:1 plot.
const String projectSelectColumns =
    'id,name,location,status,rooms,palette_index,created_at,updated_at,'
    'floor_plan,'
    'plots(id,shape_type,width_m,length_m,area_sqm,perimeter_m,polygon_points)';

/// Maps a `projects` row (with the embedded `plots` row) onto the domain entity.
Project projectFromRow(Map<String, dynamic> row) {
  final Map<String, dynamic>? plotRow = _plotRow(row);

  return Project(
    id: row['id'] as String,
    name: (row['name'] as String?)?.trim().isNotEmpty == true
        ? (row['name'] as String).trim()
        : 'Untitled project',
    location: (row['location'] as String?)?.trim().isNotEmpty == true
        ? (row['location'] as String).trim()
        : 'Unassigned',
    land: plotRow == null ? _missingLand() : landFromRow(plotRow),
    rooms: (row['rooms'] as num?)?.toInt() ?? 0,
    updatedAt: _date(row['updated_at']) ?? DateTime.now(),
    createdAt: _date(row['created_at']),
    status: ProjectStatus.fromDb(row['status'] as String?),
    paletteIndex: (row['palette_index'] as num?)?.toInt() ?? 0,
    floorPlan: FloorPlan.fromJson(row['floor_plan']),
  );
}

/// Rebuilds a [LandPlot] from a `plots` row.
LandPlot landFromRow(Map<String, dynamic> plot) {
  final PlotShapeType shapeType =
      PlotShapeType.fromDb(plot['shape_type'] as String?);

  return LandPlot.fromStored(
    shapeType: shapeType,
    areaSqm: (plot['area_sqm'] as num?)?.toDouble() ?? 0,
    perimeterMeters: (plot['perimeter_m'] as num?)?.toDouble() ?? 0,
    widthMeters: (plot['width_m'] as num?)?.toDouble(),
    lengthMeters: (plot['length_m'] as num?)?.toDouble(),
    points: _points(plot['polygon_points']),
  );
}

/// Parameters for the `create_project_with_plot` RPC. Area and perimeter are
/// recomputed server-side; the client values are informational only.
Map<String, dynamic> createProjectRpcParams({
  required String name,
  required String location,
  required LandPlot land,
}) {
  return <String, dynamic>{
    'p_name': name,
    'p_location': location.isEmpty ? null : location,
    'p_shape_type': land.shapeType.dbValue,
    'p_width_m': land.isPolygon ? null : land.widthMeters,
    'p_length_m': land.isPolygon ? null : land.lengthMeters,
    'p_polygon_points': land.polygonPointsJson,
  };
}

Map<String, dynamic>? _plotRow(Map<String, dynamic> row) {
  final Object? plots = row['plots'];
  if (plots is List && plots.isNotEmpty) {
    final Object? first = plots.first;
    if (first is Map) return Map<String, dynamic>.from(first);
  }
  if (plots is Map) return Map<String, dynamic>.from(plots);
  return null;
}

List<PlotPoint> _points(Object? raw) {
  if (raw is! List) return const <PlotPoint>[];

  final List<PlotPoint> points = <PlotPoint>[];
  for (final Object? entry in raw) {
    if (entry is Map) {
      final Object? x = entry['x'];
      final Object? y = entry['y'];
      if (x is num && y is num) {
        points.add(PlotPoint(x: x.toDouble(), y: y.toDouble()));
      }
    }
  }
  return points;
}

DateTime? _date(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toLocal() : null;

/// Placeholder for legacy rows whose plot never got written. Such a project
/// cannot open the room designer until a boundary is saved.
LandPlot _missingLand() => LandPlot.fromStored(
      shapeType: PlotShapeType.rectangle,
      areaSqm: 0,
      perimeterMeters: 0,
    );
