import '../../../../core/geometry/plot_geometry.dart';
import '../../projects/domain/entities/land_plot.dart';
import 'entities/floor_plan.dart';
import 'entities/room.dart';
import 'entities/site_zone.dart';

/// How serious a rule break is. Errors block saving; warnings are advisory and
/// still let the plan be stored, because real design work is iterative.
enum RuleSeverity { error, warning }

/// One failed check, tied to a room for highlighting on the canvas.
class RuleViolation {
  const RuleViolation({
    required this.code,
    required this.message,
    required this.severity,
    this.roomId,
  });

  final String code;
  final String message;
  final RuleSeverity severity;
  final String? roomId;

  bool get isError => severity == RuleSeverity.error;

  @override
  String toString() => '[$severity] $code: $message';
}

/// Structural and legal limits applied to every floor plan.
///
/// Pure functions over domain objects: no Flutter, no network, so the whole
/// rule set is unit-testable and can be mirrored in SQL later.
class BuildingRules {
  const BuildingRules._();

  /// Minimum usable floor area for any room.
  static const double minRoomAreaSqm = 4.0;

  /// Minimum wall length, so a room is never a sliver.
  static const double minRoomSideM = 1.5;

  /// Clearance a building must keep from the land boundary.
  static const double boundarySetbackM = 0.5;

  /// Opening size envelopes.
  static const double minDoorWidthM = 0.7;
  static const double maxDoorWidthM = 2.4;
  static const double minWindowWidthM = 0.4;
  static const double maxWindowWidthM = 4.0;

  /// Wall length left clear at each wall end next to an opening.
  static const double openingEndMarginM = 0.1;

  /// Guard rails so a plan stays editable on the canvas.
  static const int maxRooms = 12;
  static const double maxCoverageRatio = 0.6;
  static const int maxZones = 20;

  /// Runs every check and returns the violations in drawing order.
  static List<RuleViolation> validate({
    required FloorPlan plan,
    required LandPlot land,
  }) {
    final List<RuleViolation> violations = <RuleViolation>[];
    final List<PlotPoint> boundary = land.corners;

    if (plan.rooms.isEmpty && plan.zones.isEmpty) {
      return violations;
    }

    if (boundary.length >= 3) {
      for (final Room room in plan.rooms) {
        _checkInsideBoundary(room, boundary, violations);
        _checkSetback(room, boundary, violations);
      }
    }

    for (final Room room in plan.rooms) {
      _checkSize(room, violations);
      _checkOpenings(room, violations);

      if (!room.hasDoor) {
        violations.add(
          RuleViolation(
            code: 'room_without_door',
            message: '${room.name} has no door yet.',
            severity: RuleSeverity.warning,
            roomId: room.id,
          ),
        );
      }
    }

    for (final (int, int) pair in _overlappingPairs(plan.rooms)) {
      final Room a = plan.rooms[pair.$1];
      final Room b = plan.rooms[pair.$2];
      violations.add(
        RuleViolation(
          code: 'rooms_overlap',
          message: '${a.name} overlaps ${b.name}.',
          severity: RuleSeverity.error,
          roomId: b.id,
        ),
      );
    }

    if (plan.count > maxRooms) {
      violations.add(
        RuleViolation(
          code: 'too_many_rooms',
          message: 'A single-storey plan is limited to $maxRooms rooms.',
          severity: RuleSeverity.warning,
        ),
      );
    }

    _checkZones(plan, boundary, violations);

    if (land.areaSqm > 0 && plan.builtArea / land.areaSqm > maxCoverageRatio) {
      violations.add(
        RuleViolation(
          code: 'coverage_exceeded',
          message:
              'Footprint covers '
              '${(plan.builtArea / land.areaSqm * 100).round()}% of the land; '
              'keep it under ${(maxCoverageRatio * 100).round()}%.',
          severity: RuleSeverity.warning,
        ),
      );
    }

    return violations;
  }

  /// Site zones must stay on the land and out of the building footprint.
  static void _checkZones(
    FloorPlan plan,
    List<PlotPoint> boundary,
    List<RuleViolation> violations,
  ) {
    if (plan.zones.isEmpty) return;

    if (plan.zoneCount > maxZones) {
      violations.add(
        RuleViolation(
          code: 'too_many_zones',
          message: 'A site plan is limited to $maxZones outdoor areas.',
          severity: RuleSeverity.warning,
        ),
      );
    }

    for (final SiteZone zone in plan.zones) {
      if (zone.width < zone.kind.minimumSizeM ||
          zone.height < zone.kind.minimumSizeM) {
        violations.add(
          RuleViolation(
            code: 'zone_too_small',
            message:
                '${zone.label} must be at least '
                '${zone.kind.minimumSizeM.toStringAsFixed(1)} m on each side.',
            severity: RuleSeverity.error,
            roomId: zone.id,
          ),
        );
      }

      if (boundary.length >= 3) {
        for (final (double, double) corner in <(double, double)>[
          (zone.x, zone.y),
          (zone.right, zone.y),
          (zone.right, zone.bottom),
          (zone.x, zone.bottom),
        ]) {
          if (!polygonContainsPoint(
            boundary,
            PlotPoint(x: corner.$1, y: corner.$2),
          )) {
            violations.add(
              RuleViolation(
                code: 'zone_outside_plot',
                message: '${zone.label} crosses the land boundary.',
                severity: RuleSeverity.error,
                roomId: zone.id,
              ),
            );
            break;
          }
        }
      }

      for (final Room room in plan.rooms) {
        if (zone.overlapsRect(room.x, room.y, room.width, room.height)) {
          violations.add(
            RuleViolation(
              code: 'zone_over_building',
              message: '${zone.label} overlaps ${room.name}.',
              severity: RuleSeverity.warning,
              roomId: zone.id,
            ),
          );
          break;
        }
      }
    }
  }

  /// Indices of overlapping room pairs, in plan order.
  ///
  /// Rooms are axis-aligned, so sorting by left edge and stopping the inner
  /// loop at the first room that starts to the right of the current one turns
  /// the all-pairs scan into a sweep. A 200-room import is then hundreds of
  /// comparisons instead of tens of thousands.
  static List<(int, int)> _overlappingPairs(List<Room> rooms) {
    if (rooms.length < 2) return const <(int, int)>[];

    final List<int> order = <int>[for (int i = 0; i < rooms.length; i++) i]
      ..sort((int a, int b) => rooms[a].x.compareTo(rooms[b].x));

    final Set<int> seen = <int>{};
    final List<(int, int)> pairs = <(int, int)>[];
    for (int i = 0; i < order.length; i++) {
      final Room a = rooms[order[i]];
      for (int j = i + 1; j < order.length; j++) {
        final Room b = rooms[order[j]];
        // b starts at or after a.right: every later room starts even further
        // right, and `overlaps` needs a strict overlap on both axes.
        if (b.x >= a.right - 0.01) break;
        if (!a.overlaps(b)) continue;
        final int low = order[i] < order[j] ? order[i] : order[j];
        final int high = order[i] < order[j] ? order[j] : order[i];
        if (seen.add(low * rooms.length + high)) pairs.add((low, high));
      }
    }
    pairs.sort(
      ((int, int) a, (int, int) b) =>
          a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1),
    );
    return pairs;
  }

  /// Errors only: what must be fixed before the plan can be saved.
  static List<RuleViolation> errorsOf(List<RuleViolation> violations) =>
      violations.where((RuleViolation v) => v.isError).toList(growable: false);

  static bool canSave(List<RuleViolation> violations) =>
      errorsOf(violations).isEmpty;

  static void _checkInsideBoundary(
    Room room,
    List<PlotPoint> boundary,
    List<RuleViolation> violations,
  ) {
    final List<PlotPoint> corners = _corners(room);
    final bool inside = corners.every(
      (PlotPoint corner) => polygonContainsPoint(boundary, corner),
    );

    if (!inside) {
      violations.add(
        RuleViolation(
          code: 'room_outside_plot',
          message: '${room.name} crosses the land boundary.',
          severity: RuleSeverity.error,
          roomId: room.id,
        ),
      );
    }
  }

  static void _checkSetback(
    Room room,
    List<PlotPoint> boundary,
    List<RuleViolation> violations,
  ) {
    final List<PlotPoint> probes = <PlotPoint>[
      ..._corners(room),
      PlotPoint(x: room.x + room.width / 2, y: room.y),
      PlotPoint(x: room.right, y: room.y + room.height / 2),
      PlotPoint(x: room.x + room.width / 2, y: room.bottom),
      PlotPoint(x: room.x, y: room.y + room.height / 2),
    ];

    final bool inside = probes.every(
      (PlotPoint probe) => polygonContainsPoint(boundary, probe),
    );
    if (!inside) return; // already reported as room_outside_plot

    double clearance = double.infinity;
    for (final PlotPoint probe in probes) {
      final double distance = distanceToPolygonBoundary(boundary, probe);
      if (distance < clearance) clearance = distance;
    }

    if (clearance + 0.001 < boundarySetbackM) {
      violations.add(
        RuleViolation(
          code: 'room_near_boundary',
          message:
              '${room.name} keeps only '
              '${clearance.toStringAsFixed(2)} m from the boundary '
              '(minimum ${boundarySetbackM.toStringAsFixed(1)} m).',
          severity: RuleSeverity.warning,
          roomId: room.id,
        ),
      );
    }
  }

  static void _checkSize(Room room, List<RuleViolation> violations) {
    if (room.area + 0.001 < minRoomAreaSqm) {
      violations.add(
        RuleViolation(
          code: 'room_too_small',
          message:
              '${room.name} is ${room.area.toStringAsFixed(1)} m²; '
              'the minimum is ${minRoomAreaSqm.toStringAsFixed(0)} m².',
          severity: RuleSeverity.error,
          roomId: room.id,
        ),
      );
      return;
    }

    if (room.shortestSide + 0.001 < minRoomSideM) {
      violations.add(
        RuleViolation(
          code: 'room_side_too_short',
          message:
              '${room.name} has a side of '
              '${room.shortestSide.toStringAsFixed(2)} m; minimum '
              '${minRoomSideM.toStringAsFixed(1)} m.',
          severity: RuleSeverity.error,
          roomId: room.id,
        ),
      );
    }
  }

  static void _checkOpenings(Room room, List<RuleViolation> violations) {
    for (final RoomOpening opening in room.openings) {
      final double min = opening.kind == OpeningKind.door
          ? minDoorWidthM
          : minWindowWidthM;
      final double max = opening.kind == OpeningKind.door
          ? maxDoorWidthM
          : maxWindowWidthM;

      if (opening.width + 0.001 < min || opening.width - 0.001 > max) {
        violations.add(
          RuleViolation(
            code: 'opening_size_invalid',
            message:
                '${opening.kind.label} in ${room.name} is '
                '${opening.width.toStringAsFixed(2)} m wide; allowed '
                '${min.toStringAsFixed(1)}–${max.toStringAsFixed(1)} m.',
            severity: RuleSeverity.error,
            roomId: room.id,
          ),
        );
      }

      final double wall = room.wallLength(opening.side);
      if (opening.offset < openingEndMarginM - 0.001 ||
          opening.endOffset > wall - openingEndMarginM + 0.001) {
        violations.add(
          RuleViolation(
            code: 'opening_out_of_wall',
            message:
                '${opening.kind.label} in ${room.name} does not fit the '
                '${opening.side.label.toLowerCase()} wall '
                '(${wall.toStringAsFixed(2)} m).',
            severity: RuleSeverity.error,
            roomId: room.id,
          ),
        );
      }
    }

    for (final WallSide side in WallSide.values) {
      final List<RoomOpening> onWall = room.openingsOn(side)
        ..sort((RoomOpening a, RoomOpening b) => a.offset.compareTo(b.offset));

      for (int i = 1; i < onWall.length; i++) {
        if (onWall[i].offset + 0.001 < onWall[i - 1].endOffset) {
          violations.add(
            RuleViolation(
              code: 'openings_overlap',
              message:
                  'Openings overlap on the '
                  '${side.label.toLowerCase()} wall of ${room.name}.',
              severity: RuleSeverity.error,
              roomId: room.id,
            ),
          );
        }
      }
    }
  }

  static List<PlotPoint> _corners(Room room) => <PlotPoint>[
    PlotPoint(x: room.x, y: room.y),
    PlotPoint(x: room.right, y: room.y),
    PlotPoint(x: room.right, y: room.bottom),
    PlotPoint(x: room.x, y: room.bottom),
  ];
}
