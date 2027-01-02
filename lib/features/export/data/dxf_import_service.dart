import 'dart:math' as math;

import '../../../core/geometry/plot_geometry.dart';
import '../../design/domain/building_rules.dart';
import '../../design/domain/entities/floor_plan.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';
import '../../projects/domain/entities/land_plot.dart';
import '../domain/plan_dxf_reader.dart';

/// A DXF file decoded into a draft plan for one project's land.
class DxfImportOutcome {
  const DxfImportOutcome({
    required this.plan,
    required this.violations,
    required this.notes,
    required this.roomCount,
    required this.zoneCount,
    required this.doorCount,
    required this.windowCount,
  });

  final FloorPlan plan;

  /// Every rule result, errors first: the sheet shows them before the user
  /// commits the import.
  final List<RuleViolation> violations;

  /// Parser and placement remarks (dropped entities, unit conversion, ...).
  final List<String> notes;

  final int roomCount;
  final int zoneCount;
  final int doorCount;
  final int windowCount;

  bool get isEmpty => plan.isEmpty && plan.zones.isEmpty;

  List<RuleViolation> get errors => BuildingRules.errorsOf(violations);

  bool get canApply => !isEmpty;
}

/// Turns the text of a `.dxf` file into a plan that fits the project's land.
///
/// The reader returns geometry in the file's own coordinates; real drawings
/// start anywhere, so this service slides the plan so its top-left corner sits
/// on the land's top-left corner and then runs [BuildingRules] on the result.
/// Nothing is stretched: a drawing that is too big keeps its true size and the
/// rule engine reports every room that falls outside the boundary.
class DxfImportService {
  const DxfImportService();

  DxfImportOutcome importInto({required String dxf, required LandPlot land}) {
    final DxfPlanReadResult read = PlanDxfReader.read(dxf);
    final List<String> notes = <String>[...read.notes];

    if (read.isEmpty) {
      return DxfImportOutcome(
        plan: FloorPlan.empty,
        violations: const <RuleViolation>[],
        notes: notes,
        roomCount: 0,
        zoneCount: 0,
        doorCount: 0,
        windowCount: 0,
      );
    }

    final List<PlotPoint> corners = land.corners;
    final PlotBounds landBounds = corners.isEmpty
        ? const PlotBounds(minX: 0, maxX: 0, minY: 0, maxY: 0)
        : PlotBounds.of(corners);

    final PlotBounds drawing = _boundsOf(read);
    final double dx = corners.isEmpty
        ? -drawing.minX
        : landBounds.minX - drawing.minX;
    final double dy = corners.isEmpty
        ? -drawing.minY
        : landBounds.minY - drawing.minY;

    if (read.hasBoundary) {
      final PlotBounds filePlot = PlotBounds.of(read.boundary);
      final bool matches =
          (filePlot.width - landBounds.width).abs() <= 0.05 &&
          (filePlot.height - landBounds.height).abs() <= 0.05;
      notes.add(
        matches
            ? 'The drawing boundary matches this project’s land '
                  '(${_metres(landBounds.width)} × ${_metres(landBounds.height)} m).'
            : 'The drawing boundary is ${_metres(filePlot.width)} × '
                  '${_metres(filePlot.height)} m, the land is '
                  '${_metres(landBounds.width)} × ${_metres(landBounds.height)} m. '
                  'The plan was aligned to the top-left corner.',
      );
    } else {
      notes.add(
        'The drawing has no SITE boundary; the plan was aligned to the '
        'top-left corner of the land.',
      );
    }

    if (drawing.width > landBounds.width + 0.01 ||
        drawing.height > landBounds.height + 0.01) {
      notes.add(
        'The drawing is larger than the land, so some rooms land '
        'outside the boundary.',
      );
    }

    final FloorPlan plan = FloorPlan(
      rooms: <Room>[
        for (final Room room in read.rooms)
          room.copyWith(x: room.x + dx, y: room.y + dy),
      ],
      zones: <SiteZone>[
        for (final SiteZone zone in read.zones)
          zone.copyWith(x: zone.x + dx, y: zone.y + dy),
      ],
    );

    final List<RuleViolation> violations = BuildingRules.validate(
      plan: plan,
      land: land,
    );
    violations.sort(
      (RuleViolation a, RuleViolation b) =>
          a.isError == b.isError ? 0 : (a.isError ? -1 : 1),
    );

    return DxfImportOutcome(
      plan: plan,
      violations: violations,
      notes: notes,
      roomCount: plan.count,
      zoneCount: plan.zoneCount,
      doorCount: plan.rooms.fold<int>(
        0,
        (int sum, Room room) =>
            sum +
            room.openings
                .where((RoomOpening o) => o.kind == OpeningKind.door)
                .length,
      ),
      windowCount: plan.rooms.fold<int>(
        0,
        (int sum, Room room) =>
            sum +
            room.openings
                .where((RoomOpening o) => o.kind == OpeningKind.window)
                .length,
      ),
    );
  }

  /// Extents of everything the file carries, plot outline included, so the
  /// plan keeps its position inside the boundary it was drawn in.
  static PlotBounds _boundsOf(DxfPlanReadResult read) {
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final PlotPoint point in read.boundary) {
      minX = math.min(minX, point.x);
      minY = math.min(minY, point.y);
      maxX = math.max(maxX, point.x);
      maxY = math.max(maxY, point.y);
    }
    for (final Room room in read.rooms) {
      minX = math.min(minX, room.x);
      minY = math.min(minY, room.y);
      maxX = math.max(maxX, room.right);
      maxY = math.max(maxY, room.bottom);
    }
    for (final SiteZone zone in read.zones) {
      minX = math.min(minX, zone.x);
      minY = math.min(minY, zone.y);
      maxX = math.max(maxX, zone.right);
      maxY = math.max(maxY, zone.bottom);
    }
    if (minX == double.infinity) {
      return const PlotBounds(minX: 0, maxX: 0, minY: 0, maxY: 0);
    }
    return PlotBounds(minX: minX, maxX: maxX, minY: minY, maxY: maxY);
  }

  static String _metres(double value) => value.toStringAsFixed(1);
}
